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

  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<Location> _locations = [];
  List<ProfitTarget> _targets = [];
  List<LocationRanking> _rankings = [];
  List<ProfitPoint> _points = [];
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

  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<Location> get locations => List.unmodifiable(_locations);
  List<ProfitTarget> get targets => List.unmodifiable(_targets);
  List<LocationRanking> get rankings => List.unmodifiable(_rankings);
  List<ProfitPoint> get points => List.unmodifiable(_points);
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

  Future<void> load() async {
    final request = ++_request;
    _status = ViewStatus.loading;
    notifyListeners();
    try {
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
      _rankings = newRankings;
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
        _points = newPoints;
      } else {
        _points = [];
      }

      _status = ViewStatus.success;
      notifyListeners();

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

  int sessionCountFor(String locationId) =>
      _rankings
          .where((r) => r.locationId == locationId)
          .firstOrNull
          ?.sessionCount ??
      0;

  double? averageFor(String locationId) {
    final item = _rankings.where((r) => r.locationId == locationId).firstOrNull;
    if (item == null || !item.hasSessions) return null;
    return item.averageProfitPerSession;
  }

  ProfitTarget? targetFor(String id) =>
      _targets.where((t) => t.locationId == id).firstOrNull;

  String? get selectedLocationName {
    final id = _selectedLocationId;
    if (id == null) return null;
    return _locations.where((l) => l.id == id).firstOrNull?.name;
  }

  Future<void> selectLocation(String? id) async {
    _selectedLocationId = id;
    notifyListeners();
    await _refreshTrend();
  }

  Future<void> selectPeriod(EvaluationPeriod value) async {
    _period = value;
    notifyListeners();
    await load();
  }

  Future<void> _refreshTrend() async {
    final id = _selectedLocationId;
    if (id == null) {
      _points = [];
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
      _points = newPoints;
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

  Future<EvaluationReport> fetchReport() {
    final range = _currentRange();
    return repository.fetchReport(
      locations: _locations,
      from: range.from,
      to: range.to,
    );
  }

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

  Future<void> refreshWeeklyReminder() async {
    try {
      final enabled = await _reminderService.isEnabled();
      if (_disposed || enabled == _weeklyReminderEnabled) return;
      _weeklyReminderEnabled = enabled;
      notifyListeners();
    } catch (_) {

    }
  }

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
