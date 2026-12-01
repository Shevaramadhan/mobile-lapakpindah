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

/// State halaman Evaluasi: lokasi, peringkat, grafik tren, target, dan status memuat.
class EvaluationViewModel extends ChangeNotifier {
  EvaluationViewModel({
    required this.locationsRepository,
    required this.repository,
    required this.targetsRepository,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final LocationRepository locationsRepository;
  final EvaluationRepository repository;
  final ProfitTargetRepository targetsRepository;
  final DateTime Function() _now;

  ViewStatus status = ViewStatus.loading;
  String errorMessage = '';
  List<Location> locations = [];
  List<ProfitTarget> targets = [];
  List<SessionProfit> _sessions = [];
  List<LocationRanking> _remoteRankings = [];
  List<ProfitPoint> _remotePoints = [];
  String? selectedLocationId;
  EvaluationPeriod period = EvaluationPeriod.week;
  TrendGrouping get grouping => period == EvaluationPeriod.week
      ? TrendGrouping.daily
      : TrendGrouping.weekly;
  bool deleting = false;
  int _request = 0;
  int _trendRequest = 0;
  bool _disposed = false;

  ({DateTime? from, DateTime? to}) _currentRange() {
    if (period == EvaluationPeriod.all) return (from: null, to: null);
    final today = _now();
    final start = switch (period) {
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
    status = ViewStatus.loading;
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

        locations = newLocations;
        _remoteRankings = newRankings;
        targets = newTargets;
        if (!locations.any((l) => l.id == selectedLocationId)) {
          selectedLocationId =
              newRankings.where((r) => r.hasSessions).firstOrNull?.locationId ??
              locations.firstOrNull?.id;
        }

        if (selectedLocationId != null) {
          final newPoints = await repository.fetchTrend(
            locationId: selectedLocationId!,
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

        locations = newLocations;
        _sessions = newSessions;
        targets = newTargets;
        if (!locations.any((l) => l.id == selectedLocationId)) {
          selectedLocationId = locations.firstOrNull?.id;
        }
      }

      status = ViewStatus.success;
    } on ApiException catch (e, st) {
      if (_disposed || request != _request) return;
      AppLogger.error(
        'Gagal memuat evaluasi dari server',
        tag: 'evaluasi',
        error: e,
        stackTrace: st,
      );
      errorMessage = e.message;
      status = ViewStatus.error;
    } catch (e, st) {
      if (_disposed || request != _request) return;
      AppLogger.error(
        'Gagal memuat evaluasi',
        tag: 'evaluasi',
        error: e,
        stackTrace: st,
      );
      errorMessage = 'Data evaluasi gagal dimuat. Coba lagi.';
      status = ViewStatus.error;
    }
    notifyListeners();
  }

  /// Peringkat lokasi terurut dari rata-rata laba per sesi tertinggi (FR-16).
  List<LocationRanking> get rankings {
    if (repository.isRemote) return List.unmodifiable(_remoteRankings);
    final items = <LocationRanking>[];
    for (final location in locations) {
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
    final start = switch (period) {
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
      selectedLocationId == null ? [] : sessionsFor(selectedLocationId!),
      grouping,
    );
  }

  /// Target aktif untuk lokasi yang sedang ditampilkan.
  ProfitTarget? targetFor(String id) =>
      targets.where((t) => t.locationId == id).firstOrNull;

  /// Event pilihan lokasi: ranking, grafik, dan kartu target ikut berubah.
  void selectLocation(String? id) {
    selectedLocationId = id;
    notifyListeners();
    if (repository.isRemote) {
      _refreshTrend();
    }
  }

  /// Event filter periode; grafik mingguan mengikuti periode selain 7 hari.
  void selectPeriod(EvaluationPeriod value) {
    period = value;
    notifyListeners();
    if (repository.isRemote) {
      load();
    }
  }

  Future<void> _refreshTrend() async {
    final id = selectedLocationId;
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
      locations: locations,
      from: range.from,
      to: range.to,
    );
  }

  /// Hapus target, bukan lokasi atau riwayat laba.
  Future<bool> deleteTarget(ProfitTarget target) async {
    if (deleting) return false;
    deleting = true;
    notifyListeners();
    try {
      await targetsRepository.delete(target.id);
      if (_disposed) return false;
      targets = targets.where((t) => t.id != target.id).toList();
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
      deleting = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
