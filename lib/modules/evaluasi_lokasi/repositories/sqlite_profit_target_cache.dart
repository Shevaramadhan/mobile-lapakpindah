import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/db_helper.dart';
import '../../../core/database/db_schema.dart';
import '../../../core/utils/app_logger.dart';
import '../models/profit_target.dart';

class SqliteProfitTargetCache {
  SqliteProfitTargetCache({DbHelper? dbHelper})
    : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;

  Future<void> replaceAll(List<ProfitTarget> targets, {int userId = 1}) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {

        await txn.insert(DbTables.users, {
          'id': userId,
          'display_name': 'Pengguna Lokal',
          'phone': 'cache-$userId',
          'pin_hash': '',
        }, conflictAlgorithm: ConflictAlgorithm.ignore);

        await txn.delete(DbTables.profitTargets);

        for (final target in targets) {
          final locId = int.tryParse(target.locationId);
          if (locId == null) continue;

          await txn.insert(DbTables.locations, {
            'id': locId,
            'user_id': userId,
            'name': target.locationName ?? 'Lokasi #$locId',
          }, conflictAlgorithm: ConflictAlgorithm.ignore);

          await txn.insert(
            DbTables.profitTargets,
            target.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyinkronkan cache SQLite profit_targets',
        tag: 'evaluasi.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> upsert(ProfitTarget target, {int userId = 1}) async {
    if (kIsWeb) return;
    final locId = int.tryParse(target.locationId);
    if (locId == null) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await txn.insert(DbTables.users, {
          'id': userId,
          'display_name': 'Pengguna Lokal',
          'phone': 'cache-$userId',
          'pin_hash': '',
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert(DbTables.locations, {
          'id': locId,
          'user_id': userId,
          'name': target.locationName ?? 'Lokasi #$locId',
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert(
          DbTables.profitTargets,
          target.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan cache SQLite profit_targets',
        tag: 'evaluasi.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> deleteById(int id) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.delete(DbTables.profitTargets, where: 'id = ?', whereArgs: [id]);
    } catch (e, st) {
      AppLogger.error(
        'Gagal menghapus cache SQLite profit_targets',
        tag: 'evaluasi.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<List<ProfitTarget>> readAll() async {
    if (kIsWeb) return const [];
    try {
      final db = await _dbHelper.database;
      final rows = await db.rawQuery('''
        SELECT pt.id, pt.location_id, pt.amount, l.name AS location_name
        FROM ${DbTables.profitTargets} pt
        LEFT JOIN ${DbTables.locations} l ON l.id = pt.location_id
        ORDER BY l.name ASC, pt.id ASC
      ''');
      return rows.map(ProfitTarget.fromMap).toList();
    } catch (e, st) {
      AppLogger.error(
        'Gagal membaca cache SQLite profit_targets',
        tag: 'evaluasi.cache',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }
}
