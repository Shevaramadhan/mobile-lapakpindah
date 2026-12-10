import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/database/db_schema.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense_limit.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';

/// Cache SQLite untuk Modul 2 memakai Singleton [DbHelper] (NFR-01).
///
/// Menyimpan salinan sesi aktif, pengeluaran, batas anggaran, dan biaya tetap
/// lokasi dari server agar tetap terbaca ketika koneksi terputus di lapangan.
class SqlitePengeluaranCache {
  SqlitePengeluaranCache({DbHelper? dbHelper})
    : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;

  Future<void> _ensureUser(DatabaseExecutor txn, int userId) async {
    await txn.insert(DbTables.users, {
      'id': userId,
      'display_name': 'Pengguna Lokal',
      'phone': 'cache-$userId',
      'pin_hash': '',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> _ensureLocation(
    DatabaseExecutor txn, {
    required int userId,
    required int locationId,
    required String locationName,
  }) async {
    await _ensureUser(txn, userId);
    await txn.insert(DbTables.locations, {
      'id': locationId,
      'user_id': userId,
      'name': locationName.isEmpty ? 'Lokasi #$locationId' : locationName,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> _ensureSession(
    DatabaseExecutor txn, {
    required int userId,
    required int sessionId,
    SessionInfo? session,
    String status = 'selesai',
  }) async {
    final locationId = int.tryParse(session?.locationId ?? '') ?? 1;
    await _ensureLocation(
      txn,
      userId: userId,
      locationId: locationId,
      locationName: session?.locationName ?? 'Lokasi #$locationId',
    );

    if (status == 'aktif') {
      await txn.update(
        DbTables.salesSessions,
        {'status': 'selesai'},
        where: 'user_id = ? AND status = ? AND id != ?',
        whereArgs: [userId, 'aktif', sessionId],
      );
    }

    final existing = await txn.query(
      DbTables.salesSessions,
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );

    final openIso = (session?.openTime ?? DateTime.now())
        .toUtc()
        .toIso8601String();
    final closeIso = (session?.plannedCloseTime ?? DateTime.now())
        .toUtc()
        .toIso8601String();

    if (existing.isEmpty) {
      await txn.insert(DbTables.salesSessions, {
        'id': sessionId,
        'user_id': userId,
        'location_id': locationId,
        'opened_at': openIso,
        'planned_close_at': closeIso,
        'status': status,
      });
    } else if (session != null) {
      await txn.update(
        DbTables.salesSessions,
        {
          'location_id': locationId,
          'opened_at': openIso,
          'planned_close_at': closeIso,
          'status': status,
        },
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    }
  }

  Future<void> saveActiveSession(SessionInfo? session, {int userId = 1}) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await txn.update(
          DbTables.salesSessions,
          {'status': 'selesai'},
          where: 'user_id = ? AND status = ?',
          whereArgs: [userId, 'aktif'],
        );

        if (session == null) return;
        final sessionId = int.tryParse(session.id);
        if (sessionId == null) return;
        await _ensureSession(
          txn,
          userId: userId,
          sessionId: sessionId,
          session: session,
          status: 'aktif',
        );
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan cache sesi aktif',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<SessionInfo?> readActiveSession({int userId = 1}) async {
    if (kIsWeb) return null;
    try {
      final db = await _dbHelper.database;
      final rows = await db.rawQuery(
        '''
        SELECT s.id, s.location_id, l.name AS location_name,
               s.opened_at, s.planned_close_at
          FROM ${DbTables.salesSessions} s
          JOIN ${DbTables.locations} l ON l.id = s.location_id
         WHERE s.user_id = ? AND s.status = 'aktif'
         LIMIT 1
        ''',
        [userId],
      );
      if (rows.isEmpty) return null;
      return _sessionFromRow(rows.first);
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache sesi aktif',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  Future<void> replaceExpensesForSession(
    String sessionId,
    List<Expense> expenses, {
    SessionInfo? session,
    int userId = 1,
  }) async {
    if (kIsWeb) return;
    final parsedSessionId = int.tryParse(sessionId);
    if (parsedSessionId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureSession(
          txn,
          userId: userId,
          sessionId: parsedSessionId,
          session: session,
          status: session != null ? 'aktif' : 'selesai',
        );
        await txn.delete(
          DbTables.expenses,
          where: 'session_id = ?',
          whereArgs: [parsedSessionId],
        );
        for (final expense in expenses) {
          await _insertExpenseRow(txn, expense, parsedSessionId);
        }
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyinkronkan cache pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> upsertExpense(Expense expense, {int userId = 1}) async {
    if (kIsWeb) return;
    final parsedSessionId = int.tryParse(expense.sessionId);
    if (parsedSessionId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureSession(txn, userId: userId, sessionId: parsedSessionId);
        await _insertExpenseRow(txn, expense, parsedSessionId);
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan cache pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> deleteExpense(String id) async {
    if (kIsWeb) return;
    final parsedId = int.tryParse(id);
    if (parsedId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.delete(
        DbTables.expenses,
        where: 'id = ?',
        whereArgs: [parsedId],
      );
    } catch (e, st) {
      AppLogger.error(
        'Gagal menghapus cache pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<List<Expense>> readExpensesBySession(String sessionId) async {
    if (kIsWeb) return const [];
    final parsedSessionId = int.tryParse(sessionId);
    if (parsedSessionId == null) return const [];

    try {
      final db = await _dbHelper.database;
      final rows = await db.query(
        DbTables.expenses,
        where: 'session_id = ?',
        whereArgs: [parsedSessionId],
        orderBy: 'recorded_at DESC, id DESC',
      );
      return rows.map(_expenseFromRow).toList();
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache pengeluaran sesi',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }

  Future<void> saveLimit(
    ExpenseLimit? limit, {
    required String sessionId,
    int userId = 1,
  }) async {
    if (kIsWeb) return;
    final parsedSessionId = int.tryParse(sessionId);
    if (parsedSessionId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureSession(txn, userId: userId, sessionId: parsedSessionId);
        if (limit == null) {
          await txn.delete(
            DbTables.expenseLimits,
            where: 'session_id = ?',
            whereArgs: [parsedSessionId],
          );
          return;
        }
        await txn.insert(DbTables.expenseLimits, {
          'session_id': parsedSessionId,
          'limit_amount': limit.limitAmount.round(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.update(
          DbTables.salesSessions,
          {'limit_notified': limit.notified ? 1 : 0},
          where: 'id = ?',
          whereArgs: [parsedSessionId],
        );
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan cache batas pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<ExpenseLimit?> readLimit(String sessionId) async {
    if (kIsWeb) return null;
    final parsedSessionId = int.tryParse(sessionId);
    if (parsedSessionId == null) return null;

    try {
      final db = await _dbHelper.database;
      final rows = await db.rawQuery(
        '''
        SELECT l.session_id, l.limit_amount, s.limit_notified
          FROM ${DbTables.expenseLimits} l
          JOIN ${DbTables.salesSessions} s ON s.id = l.session_id
         WHERE l.session_id = ?
         LIMIT 1
        ''',
        [parsedSessionId],
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
      return ExpenseLimit(
        sessionId: row['session_id'].toString(),
        limitAmount: (row['limit_amount'] as num).toDouble(),
        notified: (row['limit_notified'] as int? ?? 0) == 1,
      );
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache batas pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  Future<void> markLimitNotified(String sessionId) async {
    if (kIsWeb) return;
    final parsedSessionId = int.tryParse(sessionId);
    if (parsedSessionId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.update(
        DbTables.salesSessions,
        {'limit_notified': 1},
        where: 'id = ?',
        whereArgs: [parsedSessionId],
      );
    } catch (e, st) {
      AppLogger.error(
        'Gagal menandai cache notifikasi batas',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> replaceHistory(
    List<ExpenseHistoryGroup> groups, {
    int userId = 1,
  }) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        final activeRows = await txn.query(
          DbTables.salesSessions,
          columns: ['id'],
          where: 'user_id = ? AND status = ?',
          whereArgs: [userId, 'aktif'],
          limit: 1,
        );
        final activeId = activeRows.isNotEmpty
            ? activeRows.first['id'] as int
            : null;

        for (final group in groups) {
          final parsedSessionId = int.tryParse(group.session.id);
          if (parsedSessionId == null) continue;
          final isActive = parsedSessionId == activeId;
          await _ensureSession(
            txn,
            userId: userId,
            sessionId: parsedSessionId,
            session: group.session,
            status: isActive ? 'aktif' : 'selesai',
          );
          await txn.delete(
            DbTables.expenses,
            where: 'session_id = ?',
            whereArgs: [parsedSessionId],
          );
          for (final expense in group.expenses) {
            await _insertExpenseRow(txn, expense, parsedSessionId);
          }
        }
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyinkronkan cache riwayat pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<List<ExpenseHistoryGroup>> readHistoryGrouped({int userId = 1}) async {
    if (kIsWeb) return const [];
    try {
      final db = await _dbHelper.database;
      final sessionRows = await db.rawQuery(
        '''
        SELECT s.id, s.location_id, l.name AS location_name,
               s.opened_at, s.planned_close_at
          FROM ${DbTables.salesSessions} s
          JOIN ${DbTables.locations} l ON l.id = s.location_id
         WHERE s.user_id = ?
         ORDER BY s.opened_at DESC, s.id DESC
        ''',
        [userId],
      );

      final groups = <ExpenseHistoryGroup>[];
      for (final row in sessionRows) {
        final session = _sessionFromRow(row);
        final expenseRows = await db.query(
          DbTables.expenses,
          where: 'session_id = ?',
          whereArgs: [row['id']],
          orderBy: 'recorded_at DESC, id DESC',
        );
        if (expenseRows.isEmpty) continue;
        final items = expenseRows.map(_expenseFromRow).toList();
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
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache riwayat pengeluaran',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }

  Future<void> replaceFixedCosts(
    List<LocationFixedCost> fixedCosts, {
    int userId = 1,
  }) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await txn.rawDelete(
          '''
          DELETE FROM ${DbTables.locationFixedCosts}
           WHERE location_id IN (
             SELECT id FROM ${DbTables.locations} WHERE user_id = ?
           )
          ''',
          [userId],
        );

        for (final fc in fixedCosts) {
          final parsedId = int.tryParse(fc.id);
          final parsedLocId = int.tryParse(fc.locationId);
          if (parsedId == null || parsedLocId == null) continue;
          await _ensureLocation(
            txn,
            userId: userId,
            locationId: parsedLocId,
            locationName: fc.locationName,
          );
          await txn.insert(DbTables.locationFixedCosts, {
            'id': parsedId,
            'location_id': parsedLocId,
            'description': fc.description,
            'amount': fc.amount.round(),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyinkronkan cache biaya tetap',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> upsertFixedCost(LocationFixedCost fc, {int userId = 1}) async {
    if (kIsWeb) return;
    final parsedId = int.tryParse(fc.id);
    final parsedLocId = int.tryParse(fc.locationId);
    if (parsedId == null || parsedLocId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureLocation(
          txn,
          userId: userId,
          locationId: parsedLocId,
          locationName: fc.locationName,
        );
        await txn.insert(DbTables.locationFixedCosts, {
          'id': parsedId,
          'location_id': parsedLocId,
          'description': fc.description,
          'amount': fc.amount.round(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan cache biaya tetap',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> deleteFixedCost(String id) async {
    if (kIsWeb) return;
    final parsedId = int.tryParse(id);
    if (parsedId == null) return;

    try {
      final db = await _dbHelper.database;
      await db.delete(
        DbTables.locationFixedCosts,
        where: 'id = ?',
        whereArgs: [parsedId],
      );
    } catch (e, st) {
      AppLogger.error(
        'Gagal menghapus cache biaya tetap',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<List<LocationFixedCost>> readAllFixedCosts({int userId = 1}) async {
    if (kIsWeb) return const [];
    try {
      final db = await _dbHelper.database;
      final rows = await db.rawQuery(
        '''
        SELECT fc.id, fc.location_id, l.name AS location_name,
               fc.description, fc.amount
          FROM ${DbTables.locationFixedCosts} fc
          JOIN ${DbTables.locations} l ON l.id = fc.location_id
         WHERE l.user_id = ?
         ORDER BY l.name ASC, fc.id ASC
        ''',
        [userId],
      );
      return rows
          .map(
            (row) => LocationFixedCost(
              id: row['id'].toString(),
              locationId: row['location_id'].toString(),
              locationName: (row['location_name'] as String?) ?? '',
              description: row['description'] as String,
              amount: (row['amount'] as num).toDouble(),
            ),
          )
          .toList();
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache biaya tetap',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }

  Future<void> saveLocations(
    List<LocationOption> locations, {
    int userId = 1,
  }) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureUser(txn, userId);
        for (final loc in locations) {
          final parsedId = int.tryParse(loc.id);
          if (parsedId == null) continue;
          await txn.insert(DbTables.locations, {
            'id': parsedId,
            'user_id': userId,
            'name': loc.name,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan cache lokasi',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<List<LocationOption>> readLocations({int userId = 1}) async {
    if (kIsWeb) return const [];
    try {
      final db = await _dbHelper.database;
      final rows = await db.query(
        DbTables.locations,
        columns: ['id', 'name'],
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'name ASC',
      );
      return rows
          .map(
            (row) => LocationOption(
              id: row['id'].toString(),
              name: row['name'] as String,
            ),
          )
          .toList();
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache lokasi',
        tag: 'pengeluaran.cache',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }

  Future<void> _insertExpenseRow(
    DatabaseExecutor txn,
    Expense expense,
    int sessionId,
  ) async {
    final parsedId = int.tryParse(expense.id);
    if (parsedId == null) return;
    await txn.insert(DbTables.expenses, {
      'id': parsedId,
      'session_id': sessionId,
      'description': expense.description,
      'amount': expense.amount.round(),
      'category': expense.category.name,
      'receipt_photo_url': expense.receiptPhotoPath,
      'is_fixed_cost': expense.isFixedCost ? 1 : 0,
      'recorded_at': expense.recordedAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Expense _expenseFromRow(Map<String, Object?> row) => Expense(
    id: row['id'].toString(),
    sessionId: row['session_id'].toString(),
    description: row['description'] as String,
    amount: (row['amount'] as num).toDouble(),
    category: ExpenseCategory.fromString(row['category'] as String?),
    receiptPhotoPath: row['receipt_photo_url'] as String?,
    recordedAt: DateTime.parse(row['recorded_at'] as String).toLocal(),
    isFixedCost: (row['is_fixed_cost'] as int? ?? 0) == 1,
  );

  SessionInfo _sessionFromRow(Map<String, Object?> row) => SessionInfo(
    id: row['id'].toString(),
    locationId: row['location_id']?.toString() ?? '',
    locationName: (row['location_name'] as String?) ?? '',
    openTime: DateTime.parse(row['opened_at'] as String).toLocal(),
    plannedCloseTime: DateTime.parse(row['planned_close_at'] as String)
        .toLocal(),
  );
}
