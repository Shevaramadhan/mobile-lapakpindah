import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense_limit.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/sqlite_pengeluaran_cache.dart';

/// Error dari proses data pengeluaran (pesan siap ditampilkan ke pengguna).
class PengeluaranException implements Exception {
  final String message;
  const PengeluaranException(this.message);

  @override
  String toString() => message;
}

/// Kontrak data layer pengeluaran (MVVM Modul 2).
///
/// Mempunyai dua implementasi:
/// - [LocalPengeluaranRepository]: data contoh di memori (untuk mode tanpa server & tes).
/// - `RemotePengeluaranRepository`: terhubung ke backend Express via `ApiClient`.
abstract class PengeluaranRepository {
  /// Mengembalikan instance lokal singleton agar pemanggil lintas modul tetap kompatibel.
  factory PengeluaranRepository() => LocalPengeluaranRepository();

  /// Memilih versi server + cache SQLite jika `API_BASE_URL` terkonfigurasi.
  static PengeluaranRepository auto({ApiClient? api, DbHelper? dbHelper}) {
    final client = api ?? ApiClient.shared;
    if (client != null) {
      return RemotePengeluaranRepository(
        client,
        cache: SqlitePengeluaranCache(dbHelper: dbHelper),
      );
    }
    return LocalPengeluaranRepository();
  }

  Future<SessionInfo?> getActiveSession();

  Future<List<Expense>> applyLocationFixedCostsToSession({
    required String sessionId,
    required String locationId,
  });

  Future<void> setActiveSession(
    SessionInfo? session, {
    bool autoApplyFixedCosts = false,
  });

  Future<ExpenseLimit?> getLimit(String sessionId);

  Future<List<Expense>> fetchExpensesBySession(String sessionId);

  Future<Expense> addExpense({
    required String sessionId,
    required String description,
    required double amount,
    ExpenseCategory category = ExpenseCategory.bahanBaku,
    String? receiptPhotoPath,
    bool isFixedCost = false,
  });

  Future<Expense> updateExpense({
    required String id,
    required String description,
    required double amount,
    ExpenseCategory? category,
    String? receiptPhotoPath,
    String? previousReceiptPhotoPath,
  });

  Future<void> deleteExpense(String id);

  Future<List<Expense>> fetchAllExpenses();

  Future<List<ExpenseHistoryGroup>> fetchHistoryGroupedBySession();

  Future<ExpenseLimit> setLimit({
    required String sessionId,
    required double limitAmount,
  });

  Future<void> markLimitNotified(String sessionId);

  Future<List<LocationFixedCost>> fetchAllFixedCosts();

  Future<List<LocationFixedCost>> fetchLocationFixedCosts(String locationId);

  Future<LocationFixedCost> addLocationFixedCost({
    required String locationId,
    required String locationName,
    required String description,
    required double amount,
  });

  Future<LocationFixedCost> updateLocationFixedCost({
    required String id,
    required String description,
    required double amount,
  });

  Future<void> deleteLocationFixedCost(String id);

  Future<List<LocationOption>> fetchLocations();

  void resetForTesting();
}

/// Implementasi lokal di memori dengan seed data sesuai desain Figma (Frame 1):
/// - Sesi aktif di "CFD Jam Gadang" (06.10 - 10.30)
/// - Batas pengeluaran Rp 200.000
/// - 5 catatan pengeluaran awal (total Rp 160.000, 80% terpakai)
class LocalPengeluaranRepository implements PengeluaranRepository {
  static final LocalPengeluaranRepository _instance =
      LocalPengeluaranRepository._internal();
  factory LocalPengeluaranRepository() => _instance;
  LocalPengeluaranRepository._internal();

  /// Reset state data ke seed awal (berguna untuk testing).
  @override
  void resetForTesting() {
    _activeSession = SessionInfo(
      id: 'session-cfd-01',
      locationId: 'demo-cfd',
      locationName: 'CFD Jam Gadang',
      openTime: DateTime(2026, 10, 13, 6, 10),
      plannedCloseTime: DateTime(2026, 10, 13, 10, 30),
    );
    _limits.clear();
    _limits['session-cfd-01'] = const ExpenseLimit(
      sessionId: 'session-cfd-01',
      limitAmount: 200000,
    );
    _expenses.clear();
    _expenses.addAll([
      Expense(
        id: 'exp-01',
        sessionId: 'session-cfd-01',
        description: 'Gas LPG',
        amount: 40000,
        category: ExpenseCategory.operasional,
        recordedAt: DateTime(2026, 10, 13, 9, 10),
      ),
      Expense(
        id: 'exp-02',
        sessionId: 'session-cfd-01',
        description: 'Plastik dan sedotan',
        amount: 25000,
        category: ExpenseCategory.kemasan,
        recordedAt: DateTime(2026, 10, 13, 8, 5),
      ),
      Expense(
        id: 'exp-03',
        sessionId: 'session-cfd-01',
        description: 'Belanja es batu',
        amount: 35000,
        category: ExpenseCategory.bahanBaku,
        recordedAt: DateTime(2026, 10, 13, 7, 25),
      ),
      Expense(
        id: 'exp-04',
        sessionId: 'session-cfd-01',
        description: 'Retribusi',
        amount: 10000,
        category: ExpenseCategory.sewaRetribusi,
        recordedAt: DateTime(2026, 10, 13, 6, 10),
        isFixedCost: true,
      ),
      Expense(
        id: 'exp-05',
        sessionId: 'session-cfd-01',
        description: 'Sewa tempat',
        amount: 50000,
        category: ExpenseCategory.sewaRetribusi,
        recordedAt: DateTime(2026, 10, 13, 6, 10),
        isFixedCost: true,
      ),
      Expense(
        id: 'exp-h01',
        sessionId: 'session-pasar-02',
        description: 'Retribusi kebersihan',
        amount: 5000,
        category: ExpenseCategory.sewaRetribusi,
        recordedAt: DateTime(2026, 10, 12, 7, 0),
        isFixedCost: true,
      ),
      Expense(
        id: 'exp-h02',
        sessionId: 'session-pasar-02',
        description: 'Bahan baku jeruk 5kg',
        amount: 75000,
        category: ExpenseCategory.bahanBaku,
        recordedAt: DateTime(2026, 10, 12, 7, 30),
      ),
      Expense(
        id: 'exp-h03',
        sessionId: 'session-gor-03',
        description: 'Sewa stan mingguan',
        amount: 100000,
        category: ExpenseCategory.sewaRetribusi,
        recordedAt: DateTime(2026, 10, 11, 6, 0),
        isFixedCost: true,
      ),
      Expense(
        id: 'exp-h04',
        sessionId: 'session-gor-03',
        description: 'Cup plastik 100 pcs',
        amount: 30000,
        category: ExpenseCategory.kemasan,
        recordedAt: DateTime(2026, 10, 11, 8, 15),
      ),
    ]);
    _notifiedSessions.clear();
  }

  SessionInfo? _activeSession = SessionInfo(
    id: 'session-cfd-01',
    locationId: 'demo-cfd',
    locationName: 'CFD Jam Gadang',
    openTime: DateTime(2026, 10, 13, 6, 10),
    plannedCloseTime: DateTime(2026, 10, 13, 10, 30),
  );

  final Map<String, ExpenseLimit> _limits = {
    'session-cfd-01': const ExpenseLimit(
      sessionId: 'session-cfd-01',
      limitAmount: 200000,
    ),
  };

  final List<Expense> _expenses = [
    Expense(
      id: 'exp-01',
      sessionId: 'session-cfd-01',
      description: 'Gas LPG',
      amount: 40000,
      category: ExpenseCategory.operasional,
      recordedAt: DateTime(2026, 10, 13, 9, 10),
    ),
    Expense(
      id: 'exp-02',
      sessionId: 'session-cfd-01',
      description: 'Plastik dan sedotan',
      amount: 25000,
      category: ExpenseCategory.kemasan,
      recordedAt: DateTime(2026, 10, 13, 8, 5),
    ),
    Expense(
      id: 'exp-03',
      sessionId: 'session-cfd-01',
      description: 'Belanja es batu',
      amount: 35000,
      category: ExpenseCategory.bahanBaku,
      recordedAt: DateTime(2026, 10, 13, 7, 25),
    ),
    Expense(
      id: 'exp-04',
      sessionId: 'session-cfd-01',
      description: 'Retribusi',
      amount: 10000,
      category: ExpenseCategory.sewaRetribusi,
      recordedAt: DateTime(2026, 10, 13, 6, 10),
      isFixedCost: true,
    ),
    Expense(
      id: 'exp-05',
      sessionId: 'session-cfd-01',
      description: 'Sewa tempat',
      amount: 50000,
      category: ExpenseCategory.sewaRetribusi,
      recordedAt: DateTime(2026, 10, 13, 6, 10),
      isFixedCost: true,
    ),
    Expense(
      id: 'exp-h01',
      sessionId: 'session-pasar-02',
      description: 'Retribusi kebersihan',
      amount: 5000,
      category: ExpenseCategory.sewaRetribusi,
      recordedAt: DateTime(2026, 10, 12, 7, 0),
      isFixedCost: true,
    ),
    Expense(
      id: 'exp-h02',
      sessionId: 'session-pasar-02',
      description: 'Bahan baku jeruk 5kg',
      amount: 75000,
      category: ExpenseCategory.bahanBaku,
      recordedAt: DateTime(2026, 10, 12, 7, 30),
    ),
    Expense(
      id: 'exp-h03',
      sessionId: 'session-gor-03',
      description: 'Sewa stan mingguan',
      amount: 100000,
      category: ExpenseCategory.sewaRetribusi,
      recordedAt: DateTime(2026, 10, 11, 6, 0),
      isFixedCost: true,
    ),
    Expense(
      id: 'exp-h04',
      sessionId: 'session-gor-03',
      description: 'Cup plastik 100 pcs',
      amount: 30000,
      category: ExpenseCategory.kemasan,
      recordedAt: DateTime(2026, 10, 11, 8, 15),
    ),
  ];

  final List<SessionInfo> _allSessions = [
    SessionInfo(
      id: 'session-cfd-01',
      locationId: 'demo-cfd',
      locationName: 'CFD Jam Gadang',
      openTime: DateTime(2026, 10, 13, 6, 10),
      plannedCloseTime: DateTime(2026, 10, 13, 10, 30),
    ),
    SessionInfo(
      id: 'session-pasar-02',
      locationId: 'demo-office',
      locationName: 'Area Perkantoran',
      openTime: DateTime(2026, 10, 12, 6, 30),
      plannedCloseTime: DateTime(2026, 10, 12, 12, 0),
    ),
    SessionInfo(
      id: 'session-gor-03',
      locationId: 'loc-gor',
      locationName: 'GOR Agus Salim',
      openTime: DateTime(2026, 10, 11, 5, 45),
      plannedCloseTime: DateTime(2026, 10, 11, 11, 0),
    ),
  ];

  final List<LocationFixedCost> _locationFixedCosts = [
    LocationFixedCost(
      id: 'lfc-cfd-01',
      locationId: 'demo-cfd',
      locationName: 'CFD Jam Gadang',
      description: 'Retribusi',
      amount: 10000,
    ),
    LocationFixedCost(
      id: 'lfc-cfd-02',
      locationId: 'demo-cfd',
      locationName: 'CFD Jam Gadang',
      description: 'Sewa tempat',
      amount: 50000,
    ),
    LocationFixedCost(
      id: 'lfc-pasar-01',
      locationId: 'demo-office',
      locationName: 'Area Perkantoran',
      description: 'Retribusi kebersihan',
      amount: 5000,
    ),
  ];

  final Set<String> _notifiedSessions = {};

  bool isSessionNotified(String sessionId) =>
      _notifiedSessions.contains(sessionId);

  @override
  Future<SessionInfo?> getActiveSession() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return _activeSession;
  }

  @override
  Future<List<Expense>> setActiveSession(
    SessionInfo? session, {
    bool autoApplyFixedCosts = false,
  }) async {
    _activeSession = session;
    if (session != null &&
        autoApplyFixedCosts &&
        session.locationId.isNotEmpty) {
      return applyLocationFixedCostsToSession(
        sessionId: session.id,
        locationId: session.locationId,
      );
    }
    return [];
  }

  @override
  Future<ExpenseLimit?> getLimit(String sessionId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return _limits[sessionId];
  }

  @override
  Future<List<Expense>> fetchExpensesBySession(String sessionId) async {
    await Future.delayed(const Duration(milliseconds: 250));
    final list = _expenses.where((e) => e.sessionId == sessionId).toList();
    list.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return List.unmodifiable(list);
  }

  @override
  Future<Expense> addExpense({
    required String sessionId,
    required String description,
    required double amount,
    ExpenseCategory category = ExpenseCategory.bahanBaku,
    String? receiptPhotoPath,
    bool isFixedCost = false,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));

    final trimmed = description.trim();
    if (trimmed.isEmpty) {
      throw const PengeluaranException('Keterangan pengeluaran wajib diisi.');
    }
    if (amount <= 0) {
      throw const PengeluaranException('Jumlah biaya harus lebih dari Rp 0.');
    }

    final newExpense = Expense(
      id: 'exp-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: sessionId,
      description: trimmed,
      amount: amount,
      category: category,
      receiptPhotoPath: receiptPhotoPath,
      recordedAt: DateTime.now(),
      isFixedCost: isFixedCost,
    );

    _expenses.add(newExpense);
    await _checkAndTriggerLimitNotification(sessionId);
    return newExpense;
  }

  @override
  Future<Expense> updateExpense({
    required String id,
    required String description,
    required double amount,
    ExpenseCategory? category,
    String? receiptPhotoPath,
    String? previousReceiptPhotoPath,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));

    final trimmed = description.trim();
    if (trimmed.isEmpty) {
      throw const PengeluaranException('Keterangan pengeluaran wajib diisi.');
    }
    if (amount <= 0) {
      throw const PengeluaranException('Jumlah biaya harus lebih dari Rp 0.');
    }

    final index = _expenses.indexWhere((e) => e.id == id);
    if (index == -1) {
      throw const PengeluaranException('Pengeluaran tidak ditemukan.');
    }

    final old = _expenses[index];
    final updated = Expense(
      id: old.id,
      sessionId: old.sessionId,
      description: trimmed,
      amount: amount,
      category: category ?? old.category,
      receiptPhotoPath: receiptPhotoPath,
      recordedAt: old.recordedAt,
      isFixedCost: old.isFixedCost,
    );

    _expenses[index] = updated;
    await _checkAndTriggerLimitNotification(old.sessionId);
    return updated;
  }

  @override
  Future<void> deleteExpense(String id) async {
    await Future.delayed(const Duration(milliseconds: 300));

    final expense = _expenses.firstWhere(
      (e) => e.id == id,
      orElse: () =>
          throw const PengeluaranException('Pengeluaran tidak ditemukan.'),
    );

    if (expense.isFixedCost) {
      throw const PengeluaranException(
        'Biaya tetap tidak dapat dihapus. Ubah di pengaturan lokasi.',
      );
    }

    _expenses.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<Expense>> fetchAllExpenses() async {
    await Future.delayed(const Duration(milliseconds: 200));
    final list = [..._expenses];
    list.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return List.unmodifiable(list);
  }

  @override
  Future<List<ExpenseHistoryGroup>> fetchHistoryGroupedBySession() async {
    await Future.delayed(const Duration(milliseconds: 200));
    final groups = <ExpenseHistoryGroup>[];

    final sessions = [..._allSessions]
      ..sort((a, b) => b.openTime.compareTo(a.openTime));

    for (final session in sessions) {
      final items = _expenses.where((e) => e.sessionId == session.id).toList()
        ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      if (items.isEmpty) continue;
      final total = items.fold<double>(0, (sum, e) => sum + e.amount);
      groups.add(
        ExpenseHistoryGroup(
          session: session,
          expenses: List.unmodifiable(items),
          total: total,
        ),
      );
    }
    return List.unmodifiable(groups);
  }

  @override
  Future<ExpenseLimit> setLimit({
    required String sessionId,
    required double limitAmount,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (limitAmount <= 0) {
      throw const PengeluaranException(
        'Batas pengeluaran harus lebih dari Rp 0.',
      );
    }
    final limit = ExpenseLimit(sessionId: sessionId, limitAmount: limitAmount);
    _limits[sessionId] = limit;
    await _checkAndTriggerLimitNotification(sessionId);
    return limit;
  }

  @override
  Future<void> markLimitNotified(String sessionId) async {
    _notifiedSessions.add(sessionId);
  }

  @override
  Future<List<LocationFixedCost>> fetchAllFixedCosts() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.unmodifiable(_locationFixedCosts);
  }

  @override
  Future<List<LocationFixedCost>> fetchLocationFixedCosts(
    String locationId,
  ) async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.unmodifiable(
      _locationFixedCosts.where((fc) => fc.locationId == locationId),
    );
  }

  @override
  Future<LocationFixedCost> addLocationFixedCost({
    required String locationId,
    required String locationName,
    required String description,
    required double amount,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final trimmed = description.trim();
    if (trimmed.isEmpty) {
      throw const PengeluaranException('Keterangan biaya tetap wajib diisi.');
    }
    if (amount <= 0) {
      throw const PengeluaranException('Jumlah biaya harus lebih dari Rp 0.');
    }

    final newFc = LocationFixedCost(
      id: 'lfc-${DateTime.now().microsecondsSinceEpoch}',
      locationId: locationId,
      locationName: locationName,
      description: trimmed,
      amount: amount,
    );
    _locationFixedCosts.add(newFc);
    return newFc;
  }

  @override
  Future<LocationFixedCost> updateLocationFixedCost({
    required String id,
    required String description,
    required double amount,
  }) async {
    await Future.delayed(const Duration(milliseconds: 250));
    final trimmed = description.trim();
    if (trimmed.isEmpty) {
      throw const PengeluaranException('Keterangan biaya tetap wajib diisi.');
    }
    if (amount <= 0) {
      throw const PengeluaranException('Jumlah biaya harus lebih dari Rp 0.');
    }

    final index = _locationFixedCosts.indexWhere((fc) => fc.id == id);
    if (index == -1) {
      throw const PengeluaranException('Biaya tetap tidak ditemukan.');
    }

    final existing = _locationFixedCosts[index];
    final updated = LocationFixedCost(
      id: existing.id,
      locationId: existing.locationId,
      locationName: existing.locationName,
      description: trimmed,
      amount: amount,
    );
    _locationFixedCosts[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteLocationFixedCost(String id) async {
    await Future.delayed(const Duration(milliseconds: 200));
    _locationFixedCosts.removeWhere((fc) => fc.id == id);
  }

  @override
  Future<List<LocationOption>> fetchLocations() async {
    return const [
      LocationOption(id: 'demo-cfd', name: 'CFD Jam Gadang'),
      LocationOption(id: 'demo-office', name: 'Area Perkantoran'),
      LocationOption(id: 'loc-gor', name: 'GOR Agus Salim'),
    ];
  }

  @override
  Future<List<Expense>> applyLocationFixedCostsToSession({
    required String sessionId,
    required String locationId,
  }) async {
    var fixedCosts = _locationFixedCosts.where(
      (fc) => fc.locationId == locationId,
    );
    // Jaga kompatibilitas test lintas modul yang masih memakai id demo lama.
    if (fixedCosts.isEmpty && locationId == 'loc-cfd') {
      fixedCosts = _locationFixedCosts.where(
        (fc) => fc.locationId == 'demo-cfd',
      );
    }
    final added = <Expense>[];

    for (final fc in fixedCosts) {
      final expense = Expense(
        id: 'exp-${DateTime.now().microsecondsSinceEpoch}-${fc.id}',
        sessionId: sessionId,
        description: fc.description,
        amount: fc.amount,
        category: ExpenseCategory.sewaRetribusi,
        recordedAt: DateTime.now(),
        isFixedCost: true,
      );
      _expenses.add(expense);
      added.add(expense);
    }

    return added;
  }

  Future<void> _checkAndTriggerLimitNotification(String sessionId) async {
    final limit = _limits[sessionId];
    if (limit == null || limit.limitAmount <= 0) return;
    if (_notifiedSessions.contains(sessionId)) return;

    final sessionExpenses = _expenses.where((e) => e.sessionId == sessionId);
    final total = sessionExpenses.fold<double>(0, (sum, e) => sum + e.amount);

    if (total >= limit.limitAmount) {
      _notifiedSessions.add(sessionId);
      final session = _allSessions.firstWhere(
        (s) => s.id == sessionId,
        orElse: () =>
            _activeSession ??
            SessionInfo(
              id: sessionId,
              locationName: 'Lokasi Sesi',
              openTime: DateTime.now(),
              plannedCloseTime: DateTime.now().add(const Duration(hours: 4)),
            ),
      );

      try {
        await NotificationService().showExpenseLimitWarning(
          sessionId: sessionId,
          locationName: session.locationName,
          total: total,
          limit: limit.limitAmount,
        );
      } catch (e, st) {
        AppLogger.error(
          'Notifikasi batas pengeluaran tidak aktif di lingkungan ini',
          tag: 'pengeluaran.notif',
          error: e,
          stackTrace: st,
        );
      }
    }
  }
}

/// Satu kelompok riwayat: sesi + daftar pengeluaran + total (FR-10).
class ExpenseHistoryGroup {
  final SessionInfo session;
  final List<Expense> expenses;
  final double total;

  const ExpenseHistoryGroup({
    required this.session,
    required this.expenses,
    required this.total,
  });
}
