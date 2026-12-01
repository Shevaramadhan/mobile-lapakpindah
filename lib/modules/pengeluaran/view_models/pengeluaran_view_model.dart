// foundation.dart (bukan material.dart): ViewModel tidak bergantung widget UI.
import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense_limit.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';

/// ViewModel DAFTAR Pengeluaran (M3: MVVM, Modul 2).
class PengeluaranViewModel extends ChangeNotifier {
  PengeluaranViewModel({PengeluaranRepository? repository})
    : _repository =
          repository ??
          (ApiClient.shared != null
              ? RemotePengeluaranRepository(ApiClient.shared!)
              : LocalPengeluaranRepository());

  final PengeluaranRepository _repository;

  // ── State layar ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  SessionInfo? _activeSession;
  List<Expense> _expenses = [];
  ExpenseLimit? _limit;

  /// Kategori yang sedang difilter pada daftar (FR-07). null = semua.
  ExpenseCategory? _selectedCategory;

  /// Riwayat seluruh sesi (FR-10).
  List<ExpenseHistoryGroup> _historyGroups = [];
  ViewStatus _historyStatus = ViewStatus.loading;

  /// Daftar biaya tetap seluruh lokasi (FR-08).
  List<LocationFixedCost> _fixedCosts = [];
  ViewStatus _fixedCostsStatus = ViewStatus.loading;

  // ── Getter untuk UI ──
  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  SessionInfo? get activeSession => _activeSession;
  bool get hasActiveSession => _activeSession != null;
  String? get activeSessionId => _activeSession?.id;
  List<Expense> get expenses => _expenses;
  ExpenseLimit? get limit => _limit;
  bool get hasLimit => _limit != null;

  ExpenseCategory? get selectedCategory => _selectedCategory;

  List<Expense> get filteredExpenses {
    if (_selectedCategory == null) return _expenses;
    return _expenses.where((e) => e.category == _selectedCategory).toList();
  }

  List<ExpenseHistoryGroup> get historyGroups => _historyGroups;
  ViewStatus get historyStatus => _historyStatus;

  List<LocationFixedCost> get fixedCosts => _fixedCosts;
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

  // ── Memuat data layar (Frame 1 / 11) ──

  Future<void> loadData() async {
    _status = ViewStatus.loading;
    notifyListeners();

    try {
      _activeSession = await _repository.getActiveSession();

      if (_activeSession == null) {
        _expenses = [];
        _limit = null;
      } else {
        final sessionId = _activeSession!.id;
        _expenses = await _repository.fetchExpensesBySession(sessionId);
        _limit = await _repository.getLimit(sessionId);
      }
      _status = ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = ViewStatus.error;
    } catch (e) {
      _errorMessage = e.toString();
      _status = ViewStatus.error;
    }
    notifyListeners();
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
    notifyListeners();
  }

  Future<void> refresh() async {
    await loadData();
  }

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
    } catch (_) {}

    if (_repository is RemotePengeluaranRepository) {
      try {
        await NotificationService().showExpenseLimitWarning(
          sessionId: session.id,
          locationName: session.locationName,
          total: totalExpense,
          limit: currentLimit.limitAmount,
        );
      } catch (_) {}
    }
  }

  // ── Ubah batas (FR-08/FR-09) ──

  Future<bool> setLimit(double limitAmount) async {
    final sessionId = _activeSession?.id;
    if (sessionId == null) return false;

    try {
      _limit = await _repository.setLimit(
        sessionId: sessionId,
        limitAmount: limitAmount,
      );
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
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
      if (index != -1) {
        _expenses = [..._expenses]..[index] = updated;
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteExpense(String id) async {
    try {
      await _repository.deleteExpense(id);
      _expenses = _expenses.where((e) => e.id != id).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  // ── Filter kategori (FR-07) ──

  void setCategoryFilter(ExpenseCategory? category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
  }

  // ── Riwayat seluruh sesi (FR-10) ──

  Future<void> loadHistory() async {
    _historyStatus = ViewStatus.loading;
    notifyListeners();

    try {
      _historyGroups = await _repository.fetchHistoryGroupedBySession();
      _historyStatus = ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _historyStatus = ViewStatus.error;
    } catch (e) {
      _errorMessage = e.toString();
      _historyStatus = ViewStatus.error;
    }
    notifyListeners();
  }

  // ── Biaya Tetap Lokasi (FR-08) ──

  Future<void> loadFixedCosts() async {
    _fixedCostsStatus = ViewStatus.loading;
    notifyListeners();

    try {
      _fixedCosts = await _repository.fetchAllFixedCosts();
      _fixedCostsStatus = ViewStatus.success;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fixedCostsStatus = ViewStatus.error;
    } catch (e) {
      _errorMessage = e.toString();
      _fixedCostsStatus = ViewStatus.error;
    }
    notifyListeners();
  }

  Future<List<LocationOption>> fetchLocations() => _repository.fetchLocations();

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
      _fixedCosts = [..._fixedCosts, newFc];
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteFixedCost(String id) async {
    try {
      await _repository.deleteLocationFixedCost(id);
      _fixedCosts = _fixedCosts.where((fc) => fc.id != id).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } on PengeluaranException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }
}
