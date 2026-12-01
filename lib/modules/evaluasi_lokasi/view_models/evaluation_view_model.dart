import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/view_status.dart';
import '../../sesi_lokasi/models/location.dart';
import '../../sesi_lokasi/repositories/location_repository.dart';
import '../models/evaluation_models.dart';
import '../models/profit_series.dart';
import '../models/profit_target.dart';
import '../repositories/evaluation_repository.dart';
import '../repositories/profit_target_repository.dart';
import '../services/evaluation_pdf_service.dart';
import '../services/weekly_reminder_service.dart';

/// State halaman Evaluasi: lokasi, peringkat, grafik tren, target, PDF, dan pengingat mingguan.
///
/// Seluruh field state dienkapsulasi sebagai private dengan getter read-only
/// agar perubahan state selalu mengalir satu arah lewat method ViewModel (MVVM).
class EvaluationViewModel extends ChangeNotifier {
  EvaluationViewModel({
    required this.locationsRepository,
    required this.repository,
    required this.targetsRepository,
    EvaluationPdfService? pdfService,
    WeeklyReminderService? reminderService,
    DateTime Function()? now,
  }) : _pdfService = pdfService ?? const EvaluationPdfService(),
       _reminderService = reminderService ?? DefaultWeeklyReminderService(),
       _now = now ?? DateTime.now;

  final LocationRepository locationsRepository;
  final EvaluationRepository repository;
  final ProfitTargetRepository targetsRepository;
  final EvaluationPdfService _pdfService;
  final WeeklyReminderService _reminderService;
  final DateTime Function() _now;

  // ── State private (hanya diubah melalui method ViewModel) ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<Location> _locations = [];
  List<ProfitTarget> _targets = [];
  List<SessionProfit> _sessions = [];
  List<LocationRanking> _remoteRankings = [];
  List<ProfitPoint> _remotePoints = [];
  String? _selectedLocationId;
  EvaluationPeriod _period = EvaluationPeriod.week;
  bool _deleting = false;
  bool _exportingPdf = false;
  String? _lastExportedPdfPath;
  bool _weeklyReminderEnabled = false;
  bool _updatingReminder = false;
  int _request = 0;
  int _trendRequest = 0;
  bool _disposed = false;

  // ── Getter read-only untuk View ──
  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<Location> get locations => List.unmodifiable(_locations);
  List<ProfitTarget> get targets => List.unmodifiable(_targets);
  String? get selectedLocationId => _selectedLocationId;
  EvaluationPeriod get period => _period;
  bool get deleting => _deleting;
  bool get exportingPdf => _exportingPdf;
  String? get lastExportedPdfPath => _lastExportedPdfPath;
  bool get weeklyReminderEnabled => _weeklyReminderEnabled;
  bool get updatingReminder => _updatingReminder;

  TrendGrouping get grouping => _period == EvaluationPeriod.week
      ? TrendGrouping.daily
      : TrendGrouping.weekly;

  String get periodLabel => switch (_period) {
    EvaluationPeriod.week => '7 Hari Terakhir',
    EvaluationPeriod.month => 'Bulan Ini',
    EvaluationPeriod.all => 'Semua Riwayat',
  };

  ({DateTime? from, DateTime? to}) _currentRange() {
    if (_period == EvaluationPeriod.all) return (from: null, to: null);
    final today = _now();
    final start = switch (_period) {
      EvaluationPeriod.week => DateTime(today.year, today.month, today.day - 6),
      EvaluationPeriod.month => DateTime(today.year, today.month, 1),
      EvaluationPeriod.all => DateTime(1970),
    };
    final end = DateTime(today.year, today.month, today.day + 1);
    return (from: start, to: end);
  }

  /// Ambil ulang data setelah form target ditutup atau layar aktif kembali.
  Future<void> load() async {
    final request = ++_request;
    _status = ViewStatus.loading;
    notifyListeners();
    try {
      if (repository.isRemote) {
        final range = _currentRange();
        final newLocations =
            await repository.fetchLocations() ??
            await locationsRepository.fetchAll();
        final newRankings = await repository.fetchRanking(
          locations: newLocations,
          from: range.from,
          to: range.to,
        );
        final newTargets = await targetsRepository.fetchAll();
        if (_disposed || request != _request) return;

        _locations = newLocations;
        _remoteRankings = newRankings;
        _targets = newTargets;
        if (!_locations.any((l) => l.id == _selectedLocationId)) {
          _selectedLocationId =
              newRankings.where((r) => r.hasSessions).firstOrNull?.locationId ??
              _locations.firstOrNull?.id;
        }

        if (_selectedLocationId != null) {
          final newPoints = await repository.fetchTrend(
            locationId: _selectedLocationId!,
            grouping: grouping,
            from: range.from,
            to: range.to,
          );
          if (_disposed || request != _request) return;
          _remotePoints = newPoints;
        } else {
          _remotePoints = [];
        }
      } else {
        final newLocations = await locationsRepository.fetchAll();
        final newSessions = await repository.fetchSessions();
        final newTargets = await targetsRepository.fetchAll();
        if (_disposed || request != _request) return;

        _locations = newLocations;
        _sessions = newSessions;
        _targets = newTargets;
        if (!_locations.any((l) => l.id == _selectedLocationId)) {
          _selectedLocationId = _locations.firstOrNull?.id;
        }
      }

      if (_disposed || request != _request) return;
      _status = ViewStatus.success;
      notifyListeners();
      // Sinkronkan preferensi notifikasi mingguan tanpa menahan render layar evaluasi.
      unawaited(refreshWeeklyReminder());
      return;
    } on ApiException catch (e, st) {
      if (_disposed || request != _request) return;
      AppLogger.error(
        'Gagal memuat evaluasi dari server',
        tag: 'evaluasi',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (e, st) {
      if (_disposed || request != _request) return;
      AppLogger.error(
        'Gagal memuat evaluasi',
        tag: 'evaluasi',
        error: e,
        stackTrace: st,
      );
      _errorMessage = 'Data evaluasi gagal dimuat. Coba lagi.';
      _status = ViewStatus.error;
    }
    notifyListeners();
  }

  /// Peringkat lokasi terurut dari rata-rata laba per sesi tertinggi (FR-16).
  List<LocationRanking> get rankings {
    if (repository.isRemote) return List.unmodifiable(_remoteRankings);
    final items = <LocationRanking>[];
    for (final location in _locations) {
      final sessions = sessionsFor(location.id);
      final totalSales = sessions.fold<int>(0, (sum, s) => sum + s.revenue);
      final totalExpense = sessions.fold<int>(0, (sum, s) => sum + s.expense);
      final profit = totalSales - totalExpense;
      items.add(
        LocationRanking(
          locationId: location.id,
          locationName: location.name,
          sessionCount: sessions.length,
          totalSales: totalSales,
          totalExpense: totalExpense,
          profit: profit,
          averageProfitPerSession: sessions.isEmpty
              ? 0
              : profit / sessions.length,
        ),
      );
    }
    items.sort((a, b) {
      if (a.hasSessions != b.hasSessions) return a.hasSessions ? -1 : 1;
      final byAvg = b.averageProfitPerSession.compareTo(
        a.averageProfitPerSession,
      );
      if (byAvg != 0) return byAvg;
      return a.locationName.compareTo(b.locationName);
    });
    return List.unmodifiable(items);
  }

  List<SessionProfit> sessionsFor(String locationId) {
    // Filter week/month/all hanya memilih sesi untuk analisis; target tetap per sesi.
    final today = _now();
    final start = switch (_period) {
      EvaluationPeriod.week => DateTime(today.year, today.month, today.day - 6),
      EvaluationPeriod.month => DateTime(today.year, today.month, 1),
      EvaluationPeriod.all => DateTime(1970),
    };
    final end = DateTime(today.year, today.month, today.day + 1);
    return _sessions
        .where(
          (s) =>
              s.locationId == locationId &&
              !s.date.isBefore(start) &&
              s.date.isBefore(end),
        )
        .toList();
  }

  /// Jumlah sesi untuk satu lokasi pada periode terpilih.
  int sessionCountFor(String locationId) {
    if (repository.isRemote) {
      return _remoteRankings
              .where((r) => r.locationId == locationId)
              .firstOrNull
              ?.sessionCount ??
          0;
    }
    return sessionsFor(locationId).length;
  }

  /// Rata-rata laba per sesi untuk lokasi dalam periode tampilan terpilih.
  double? averageFor(String locationId) {
    if (repository.isRemote) {
      final item = _remoteRankings
          .where((r) => r.locationId == locationId)
          .firstOrNull;
      if (item == null || !item.hasSessions) return null;
      return item.averageProfitPerSession;
    }
    final sessions = sessionsFor(locationId);
    // null berarti belum ada sesi, sehingga UI tidak menganggapnya laba nol.
    if (sessions.isEmpty) return null;
    return sessions.fold<int>(0, (sum, s) => sum + s.profit) / sessions.length;
  }

  List<ProfitPoint> get points {
    if (repository.isRemote) return List.unmodifiable(_remotePoints);
    return groupProfits(
      _selectedLocationId == null ? [] : sessionsFor(_selectedLocationId!),
      grouping,
    );
  }

  /// Target aktif untuk lokasi yang sedang ditampilkan.
  ProfitTarget? targetFor(String id) =>
      _targets.where((t) => t.locationId == id).firstOrNull;

  /// Nama lokasi yang sedang terpilih, atau null bila belum ada lokasi.
  String? get selectedLocationName {
    final id = _selectedLocationId;
    if (id == null) return null;
    return _locations.where((l) => l.id == id).firstOrNull?.name;
  }

  /// Event pilihan lokasi: ranking, grafik, dan kartu target ikut berubah.
  void selectLocation(String? id) {
    _selectedLocationId = id;
    notifyListeners();
    if (repository.isRemote) {
      _refreshTrend();
    }
  }

  /// Event filter periode; grafik mingguan mengikuti periode selain 7 hari.
  void selectPeriod(EvaluationPeriod value) {
    _period = value;
    notifyListeners();
    if (repository.isRemote) {
      load();
    }
  }

  Future<void> _refreshTrend() async {
    final id = _selectedLocationId;
    if (id == null) {
      _remotePoints = [];
      notifyListeners();
      return;
    }
    final reqId = ++_trendRequest;
    try {
      final range = _currentRange();
      final newPoints = await repository.fetchTrend(
        locationId: id,
        grouping: grouping,
        from: range.from,
        to: range.to,
      );
      if (_disposed || reqId != _trendRequest) return;
      _remotePoints = newPoints;
      notifyListeners();
    } catch (e, st) {
      AppLogger.error(
        'Gagal memuat tren lokasi $id',
        tag: 'evaluasi.trend',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Ambil ringkasan data laporan evaluasi (untuk ekspor PDF FR-19).
  Future<EvaluationReport> fetchReport() {
    final range = _currentRange();
    return repository.fetchReport(
      locations: _locations,
      from: range.from,
      to: range.to,
    );
  }

  /// FR-19: Ekspor laporan evaluasi ke file PDF di penyimpanan perangkat.
  /// Menahan tombol dengan `exportingPdf` agar tidak ditekan beruntun.
  Future<File?> exportPdf({required String ownerName}) async {
    if (_exportingPdf) return null;
    _exportingPdf = true;
    notifyListeners();
    try {
      final report = await fetchReport();
      final file = await _pdfService.saveReportPdf(
        report,
        ownerName: ownerName,
        periodLabel: periodLabel,
        generatedAt: _now(),
      );
      if (_disposed) return null;
      _lastExportedPdfPath = file.path;
      return file;
    } catch (e, st) {
      AppLogger.error(
        'Gagal mengekspor laporan PDF',
        tag: 'evaluasi.pdf',
        error: e,
        stackTrace: st,
      );
      return null;
    } finally {
      _exportingPdf = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Membagikan file PDF hasil ekspor (FR-19).
  Future<bool> sharePdf(File file) async {
    try {
      await _pdfService.shareReportPdf(file, periodLabel: periodLabel);
      return true;
    } catch (e, st) {
      AppLogger.error(
        'Gagal membagikan laporan PDF',
        tag: 'evaluasi.pdf',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  /// Membaca status tersimpan pengingat mingguan (FR-20) secara aman.
  Future<void> refreshWeeklyReminder() async {
    try {
      final enabled = await _reminderService.isEnabled();
      if (_disposed || enabled == _weeklyReminderEnabled) return;
      _weeklyReminderEnabled = enabled;
      notifyListeners();
    } catch (_) {
      // Abaikan jika SharedPreferences belum tersedia di environment pengujian terisolasi.
    }
  }

  /// FR-20: Mengaktifkan atau menonaktifkan pengingat evaluasi mingguan (Minggu 21:00).
  Future<bool> toggleWeeklyReminder(bool enabled) async {
    if (_updatingReminder) return false;
    _updatingReminder = true;
    notifyListeners();
    try {
      await _reminderService.setEnabled(enabled);
      if (_disposed) return false;
      _weeklyReminderEnabled = enabled;
      return true;
    } catch (e, st) {
      AppLogger.error(
        'Gagal mengubah jadwal pengingat mingguan',
        tag: 'evaluasi.reminder',
        error: e,
        stackTrace: st,
      );
      return false;
    } finally {
      _updatingReminder = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// FR-20: Mengirim notifikasi evaluasi sekarang untuk uji di perangkat.
  Future<bool> sendWeeklyReminderPreview() async {
    try {
      await _reminderService.sendPreview();
      return true;
    } catch (e, st) {
      AppLogger.error(
        'Gagal menampilkan pratinjau notifikasi mingguan',
        tag: 'evaluasi.reminder',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  /// Hapus target, bukan lokasi atau riwayat laba.
  Future<bool> deleteTarget(ProfitTarget target) async {
    if (_deleting) return false;
    _deleting = true;
    notifyListeners();
    try {
      await targetsRepository.delete(target.id);
      if (_disposed) return false;
      _targets = _targets.where((t) => t.id != target.id).toList();
      return true;
    } catch (e, st) {
      AppLogger.error(
        'Gagal menghapus target #${target.id}',
        tag: 'evaluasi.target',
        error: e,
        stackTrace: st,
      );
      return false;
    } finally {
      _deleting = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
