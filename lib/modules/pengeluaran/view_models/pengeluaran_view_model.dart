// foundation.dart (bukan material.dart): ViewModel tidak bergantung widget UI.
import 'package:flutter/foundation.dart';

import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense_limit.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

/// ViewModel DAFTAR Pengeluaran (M3: MVVM, Modul 2).
///
/// Seluruh state dienkapsulasi sebagai field private dengan getter read-only,
/// dilengkapi guard [_disposed] dan counter request untuk mencegah race condition.
class PengeluaranViewModel extends ChangeNotifier {
  PengeluaranViewModel({
    PengeluaranRepository? repository,
    this._sessionRepository,
    this._locationRepository,
  }) : _repository = repository ?? PengeluaranRepository.auto();

  final PengeluaranRepository _repository;
  final SessionRepository? _sessionRepository;
  final LocationRepository? _locationRepository;

  // ── State private ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  SessionInfo? _activeSession;
  List<Expense> _expenses = [];
  ExpenseLimit? _limit;
  ExpenseCategory? _selectedCategory;

  List<ExpenseHistoryGroup> _historyGroups = [];
  ViewStatus _historyStatus = ViewStatus.loading;

  List<LocationFixedCost> _fixedCosts = [];
  ViewStatus _fixedCostsStatus = ViewStatus.loading;

  int _loadRequest = 0;
  int _historyRequest = 0;
  int _fixedCostsRequest = 0;
  bool _disposed = false;

  // ── Getter read-only untuk UI ──
  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  SessionInfo? get activeSession => _activeSession;
  bool get hasActiveSession => _activeSession != null;
  String? get activeSessionId => _activeSession?.id;
  List<Expense> get expenses => List.unmodifiable(_expenses);
  ExpenseLimit? get limit => _limit;
  bool get hasLimit => _limit != null;
  ExpenseCategory? get selectedCategory => _selectedCategory;

  List<Expense> get filteredExpenses {
    if (_selectedCategory == null) return List.unmodifiable(_expenses);
    return List.unmodifiable(
      _expenses.where((e) => e.category == _selectedCategory),
    );
  }

  List<ExpenseHistoryGroup> get historyGroups =>
      List.unmodifiable(_historyGroups);
  ViewStatus get historyStatus => _historyStatus;

  List<LocationFixedCost> get fixedCosts => List.unmodifiable(_fixedCosts);
  ViewStatus get fixedCostsStatus => _fixedCostsStatus;

  double get totalExpense =>
      _expenses.fold(0, (sum, expense) => sum + expense.amount);

  double get remainingLimit {
    final limitAmount = _limit?.limitAmount;
    if (limitAmount == null) return 0;
    final sisa = limitAmount - totalExpense;
    return sisa < 0 ? 0 : sisa;
  }

  double get usagePercent {
    final limitAmount = _limit?.limitAmount;
    if (limitAmount == null || limitAmount <= 0) return 0;
    final percent = (totalExpense / limitAmount) * 100;
    return percent > 100 ? 100 : percent;
  }

  bool get isLimitReached {
    final limitAmount = _limit?.limitAmount;
    if (limitAmount == null) return false;
    return totalExpense >= limitAmount;
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  // ── Memuat data layar (Frame 1 / 11) ──

  Future<SessionInfo?> _resolveActiveSession() async {
    if (_sessionRepository != null &&
        _repository is! RemotePengeluaranRepository) {
      final active = await _sessionRepository.fetchActive();
      if (active == null) return null;
      final locationName =
          _locationRepository?.findById(active.locationId)?.name ?? 'Lokasi';
      return SessionInfo(
        id: active.id,
        locationId: active.locationId,
        locationName: locationName,
        openTime: active.openTime,
        plannedCloseTime: active.plannedCloseTime,
      );
    }
    return _repository.getActiveSession();
  }

  Future<void> loadData() async {
    final request = ++_loadRequest;
    _status = ViewStatus.loading;
    _safeNotify();

    try {
      final session = await _resolveActiveSession();
      if (_disposed || request != _loadRequest) return;

      if (session == null) {
        _activeSession = null;
        _expenses = [];
        _limit = null;
      } else {
        final loadedExpenses = await _repository.fetchExpensesBySession(
          session.id,
        );
        final loadedLimit = await _repository.getLimit(session.id);
        if (_disposed || request != _loadRequest) return;

        _activeSession = session;
        _expenses = loadedExpenses;
        _limit = loadedLimit;
      }
      _status = ViewStatus.success;
    } on ApiException catch (e, st) {
      if (_disposed || request != _loadRequest) return;
      AppLogger.error(
        'Gagal memuat pengeluaran dari server',
        tag: 'pengeluaran',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (e, st) {
      if (_disposed || request != _loadRequest) return;
      AppLogger.error(
        'Gagal memuat pengeluaran',
        tag: 'pengeluaran',
        error: e,
        stackTrace: st,
      );
      _errorMessage = 'Data pengeluaran gagal dimuat. Coba lagi.';
      _status = ViewStatus.error;
    } finally {
      if (!_disposed && request == _loadRequest) notifyListeners();
    }
  }

  Future<void> setActiveSession(
    SessionInfo? session, {
    bool autoApplyFixedCosts = true,
  }) async {
    await _repository.setActiveSession(
      session,
      autoApplyFixedCosts: autoApplyFixedCosts,
    );
    await loadData();
  }

  void applyNewExpense(Expense expense) {
    _expenses = [expense, ..._expenses];
    _status = ViewStatus.success;
    _safeNotify();
  }

  Future<void> refresh() => loadData();

  /// Menandai notifikasi batas tercapai 1x per sesi (FR-10).
  Future<void> markLimitNotifiedIfNeeded() async {
    final session = _activeSession;
    final currentLimit = _limit;
    if (session == null ||
        currentLimit == null ||
        !isLimitReached ||
        currentLimit.notified) {
      return;
    }

    _limit = ExpenseLimit(
      sessionId: currentLimit.sessionId,
      limitAmount: currentLimit.limitAmount,
      notified: true,
    );

    try {
      await _repository.markLimitNotified(session.id);
    } catch (e, st) {
      AppLogger.error(
        'Gagal menandai notifikasi batas ke repository',
        tag: 'pengeluaran.notif',
        error: e,
        stackTrace: st,
      );
    }

    if (_repository is RemotePengeluaranRepository) {
      try {
        await NotificationService().showExpenseLimitWarning(
          sessionId: session.id,
          locationName: session.locationName,
          total: totalExpense,
          limit: currentLimit.limitAmount,
        );
      } catch (e, st) {
        AppLogger.error(
          'Notifikasi batas pengeluaran lokal gagal ditampilkan',
          tag: 'pengeluaran.notif',
          error: e,
          stackTrace: st,
        );
      }
    }
  }

  // ── Ubah batas (FR-08/FR-09) ──

  Future<bool> setLimit(double limitAmount) async {
    final sessionId = _activeSession?.id;
    if (sessionId == null) return false;

    try {
      final updated = await _repository.setLimit(
        sessionId: sessionId,
        limitAmount: limitAmount,
      );
      if (_disposed) return false;
      _limit = updated;
      _safeNotify();
      return true;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan batas anggaran ke server',
        tag: 'pengeluaran.limit',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _safeNotify();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      _safeNotify();
      return false;
    }
  }

  // ── Update & Delete pengeluaran (FR-06) ──

  Future<bool> updateExpense({
    required String id,
    required String description,
    required double amount,
    ExpenseCategory? category,
    String? receiptPhotoPath,
  }) async {
    final index = _expenses.indexWhere((e) => e.id == id);
    final previousReceipt = index != -1
        ? _expenses[index].receiptPhotoPath
        : null;

    try {
      final updated = await _repository.updateExpense(
        id: id,
        description: description,
        amount: amount,
        category: category,
        receiptPhotoPath: receiptPhotoPath,
        previousReceiptPhotoPath: previousReceipt,
      );
      if (_disposed) return false;
      if (index != -1) {
        _expenses = [..._expenses]..[index] = updated;
      }
      _safeNotify();
      return true;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal memperbarui pengeluaran di server',
        tag: 'pengeluaran',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _safeNotify();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      _safeNotify();
      return false;
    }
  }

  Future<bool> deleteExpense(String id) async {
    try {
      await _repository.deleteExpense(id);
      if (_disposed) return false;
      _expenses = _expenses.where((e) => e.id != id).toList();
      _safeNotify();
      return true;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal menghapus pengeluaran di server',
        tag: 'pengeluaran',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _safeNotify();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      _safeNotify();
      return false;
    }
  }

  // ── Filter kategori (FR-07) ──

  void setCategoryFilter(ExpenseCategory? category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    _safeNotify();
  }

  // ── Riwayat seluruh sesi (FR-10) ──

  Future<void> loadHistory() async {
    final request = ++_historyRequest;
    _historyStatus = ViewStatus.loading;
    _safeNotify();

    try {
      final groups = await _repository.fetchHistoryGroupedBySession();
      if (_disposed || request != _historyRequest) return;
      _historyGroups = groups;
      _historyStatus = ViewStatus.success;
    } on ApiException catch (e, st) {
      if (_disposed || request != _historyRequest) return;
      AppLogger.error(
        'Gagal memuat riwayat pengeluaran dari server',
        tag: 'pengeluaran.history',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _historyStatus = ViewStatus.error;
    } catch (e, st) {
      if (_disposed || request != _historyRequest) return;
      AppLogger.error(
        'Gagal memuat riwayat pengeluaran',
        tag: 'pengeluaran.history',
        error: e,
        stackTrace: st,
      );
      _errorMessage = 'Riwayat pengeluaran gagal dimuat. Coba lagi.';
      _historyStatus = ViewStatus.error;
    } finally {
      if (!_disposed && request == _historyRequest) notifyListeners();
    }
  }

  // ── Biaya Tetap Lokasi (FR-08) ──

  Future<void> loadFixedCosts() async {
    final request = ++_fixedCostsRequest;
    _fixedCostsStatus = ViewStatus.loading;
    _safeNotify();

    try {
      final items = await _repository.fetchAllFixedCosts();
      if (_disposed || request != _fixedCostsRequest) return;
      _fixedCosts = items;
      _fixedCostsStatus = ViewStatus.success;
    } on ApiException catch (e, st) {
      if (_disposed || request != _fixedCostsRequest) return;
      AppLogger.error(
        'Gagal memuat biaya tetap dari server',
        tag: 'pengeluaran.fixed',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _fixedCostsStatus = ViewStatus.error;
    } catch (e, st) {
      if (_disposed || request != _fixedCostsRequest) return;
      AppLogger.error(
        'Gagal memuat biaya tetap',
        tag: 'pengeluaran.fixed',
        error: e,
        stackTrace: st,
      );
      _errorMessage = 'Biaya tetap gagal dimuat. Coba lagi.';
      _fixedCostsStatus = ViewStatus.error;
    } finally {
      if (!_disposed && request == _fixedCostsRequest) notifyListeners();
    }
  }

  Future<List<LocationOption>> fetchLocations() async {
    if (_locationRepository != null &&
        _repository is! RemotePengeluaranRepository) {
      final locations = await _locationRepository.fetchAll();
      return locations
          .map((loc) => LocationOption(id: loc.id, name: loc.name))
          .toList();
    }
    return _repository.fetchLocations();
  }

  Future<bool> addFixedCost({
    required String locationId,
    required String locationName,
    required String description,
    required double amount,
  }) async {
    try {
      final newFc = await _repository.addLocationFixedCost(
        locationId: locationId,
        locationName: locationName,
        description: description,
        amount: amount,
      );
      if (_disposed) return false;
      _fixedCosts = [..._fixedCosts, newFc];
      _safeNotify();
      return true;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal menambah biaya tetap di server',
        tag: 'pengeluaran.fixed',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _safeNotify();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      _safeNotify();
      return false;
    }
  }

  Future<bool> updateFixedCost({
    required String id,
    required String description,
    required double amount,
  }) async {
    final index = _fixedCosts.indexWhere((fc) => fc.id == id);
    if (index == -1) return false;

    try {
      final updated = await _repository.updateLocationFixedCost(
        id: id,
        description: description,
        amount: amount,
      );
      if (_disposed) return false;
      final copy = [..._fixedCosts];
      copy[index] = updated;
      _fixedCosts = copy;
      _safeNotify();
      return true;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal memperbarui biaya tetap di server',
        tag: 'pengeluaran.fixed',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _safeNotify();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      _safeNotify();
      return false;
    }
  }

  Future<bool> deleteFixedCost(String id) async {
    try {
      await _repository.deleteLocationFixedCost(id);
      if (_disposed) return false;
      _fixedCosts = _fixedCosts.where((fc) => fc.id != id).toList();
      _safeNotify();
      return true;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal menghapus biaya tetap di server',
        tag: 'pengeluaran.fixed',
        error: e,
        stackTrace: st,
      );
      _errorMessage = e.message;
      _safeNotify();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      _safeNotify();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
