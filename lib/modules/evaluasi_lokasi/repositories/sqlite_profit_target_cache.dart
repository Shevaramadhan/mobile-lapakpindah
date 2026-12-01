import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/db_helper.dart';
import '../../../core/database/db_schema.dart';
import '../../../core/utils/app_logger.dart';
import '../models/profit_target.dart';

/// Cache SQLite untuk tabel `profit_targets` memakai Singleton [DbHelper].
///
/// Menyimpan salinan target laba terbaru dari server agar tetap terbaca
/// ketika perangkat kehilangan koneksi internet di lapangan (NFR-01).
class SqliteProfitTargetCache {
  SqliteProfitTargetCache({DbHelper? dbHelper})
    : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;

  /// Menyimpan seluruh daftar target dari server ke SQLite lokal secara atomik.
  Future<void> replaceAll(
    List<ProfitTarget> targets, {
    int userId = 1,
  }) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        // Pastikan user & lokasi rujukan ada agar PRAGMA foreign_keys = ON terpenuhi.
        await txn.insert(
          DbTables.users,
          {
            'id': userId,
            'display_name': 'Pengguna Lokal',
            'phone': 'cache-$userId',
            'pin_hash': '',
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        await txn.delete(DbTables.profitTargets);

        for (final target in targets) {
          final locId = int.tryParse(target.locationId);
          if (locId == null) continue;

          await txn.insert(
            DbTables.locations,
            {
              'id': locId,
              'user_id': userId,
              'name': target.locationName ?? 'Lokasi #$locId',
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );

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

  /// Menyimpan atau memperbarui satu target di cache SQLite.
  Future<void> upsert(ProfitTarget target, {int userId = 1}) async {
    if (kIsWeb) return;
    final locId = int.tryParse(target.locationId);
    if (locId == null) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await txn.insert(
          DbTables.users,
          {
            'id': userId,
            'display_name': 'Pengguna Lokal',
            'phone': 'cache-$userId',
            'pin_hash': '',
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        await txn.insert(
          DbTables.locations,
          {
            'id': locId,
            'user_id': userId,
            'name': target.locationName ?? 'Lokasi #$locId',
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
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

  /// Menghapus satu target dari cache SQLite.
  Future<void> deleteById(int id) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.delete(
        DbTables.profitTargets,
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e, st) {
      AppLogger.error(
        'Gagal menghapus cache SQLite profit_targets',
        tag: 'evaluasi.cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Membaca seluruh target tersimpan di cache SQLite (fallback saat offline).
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
