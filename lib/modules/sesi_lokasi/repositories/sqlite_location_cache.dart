import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/database/db_schema.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';

/// Salinan daftar lokasi dari server di tabel SQLite `locations`, memakai
/// Singleton [DbHelper] (materi: Flutter SQLite Architecture).
///
/// Dipakai [RemoteLocationRepository] agar daftar lokasi tetap terbaca saat
/// internet putus di lapangan (NFR-01). Cache hanya untuk membaca; tambah,
/// ubah, dan hapus tetap butuh server.
///
/// Baris lokasi tidak pernah dihapus semua lalu diisi ulang: tabel modul lain
/// (biaya tetap, harga lokasi, target laba) memakai `ON DELETE CASCADE` ke
/// `locations`, jadi cache mereka ikut terhapus. Karena itu baris diperbarui
/// satu per satu (update, atau insert jika belum ada).
class SqliteLocationCache {
  SqliteLocationCache({DbHelper? dbHelper})
    : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;

  /// Pemilik baris cache. Server tidak mengirim id pengguna, jadi dipakai
  /// satu pengguna lokal yang sama dengan cache Modul 4.
  static const int _localUserId = 1;

  /// Menyamakan cache dengan daftar terbaru dari server.
  Future<void> replaceAll(List<Location> locations) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureLocalUser(txn);
        final ids = <int>[];
        for (final location in locations) {
          final id = int.tryParse(location.id);
          if (id == null) continue;
          ids.add(id);
          await _upsert(txn, id, location);
        }
        await _removeOthers(txn, ids);
      });
    } catch (e, st) {
      _logError('Gagal menyinkronkan cache lokasi', e, st);
    }
  }

  /// Menyimpan satu lokasi (setelah tambah/ubah berhasil di server).
  Future<void> upsert(Location location) async {
    if (kIsWeb) return;
    final id = int.tryParse(location.id);
    if (id == null) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureLocalUser(txn);
        await _upsert(txn, id, location);
      });
    } catch (e, st) {
      _logError('Gagal menyimpan cache lokasi', e, st);
    }
  }

  /// Membuang satu lokasi (setelah dihapus di server).
  Future<void> deleteById(String locationId) async {
    if (kIsWeb) return;
    final id = int.tryParse(locationId);
    if (id == null) return;
    try {
      final db = await _dbHelper.database;
      await db.delete(DbTables.locations, where: 'id = ?', whereArgs: [id]);
    } catch (e, st) {
      _logError('Gagal menghapus cache lokasi', e, st);
    }
  }

  /// Daftar lokasi tersimpan, urut nama (dipakai saat offline).
  Future<List<Location>> readAll() async {
    if (kIsWeb) return const [];
    try {
      final db = await _dbHelper.database;
      final rows = await db.query(
        DbTables.locations,
        columns: ['id', 'name', 'note', 'latitude', 'longitude'],
        orderBy: 'name COLLATE NOCASE ASC',
      );
      return rows.map(Location.fromMap).toList();
    } catch (e, st) {
      _logError('Gagal membaca cache lokasi', e, st);
      return const [];
    }
  }

  // ── Bagian dalam ──

  /// Kolom `locations.user_id` wajib merujuk ke `users` (foreign key aktif).
  Future<void> _ensureLocalUser(Transaction txn) => txn.insert(DbTables.users, {
    'id': _localUserId,
    'display_name': 'Pengguna Lokal',
    'phone': 'cache-$_localUserId',
    'pin_hash': '',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  /// Update jika baris sudah ada, insert jika belum (tanpa menghapus baris).
  Future<void> _upsert(Transaction txn, int id, Location location) async {
    final values = {
      'name': location.name,
      'note': location.note,
      'latitude': location.latitude,
      'longitude': location.longitude,
    };
    final changed = await txn.update(
      DbTables.locations,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (changed == 0) {
      await txn.insert(DbTables.locations, {
        'id': id,
        'user_id': _localUserId,
        ...values,
      });
    }
  }

  /// Membuang lokasi yang sudah tidak ada di server. Lokasi yang masih
  /// dirujuk cache sesi (`ON DELETE RESTRICT`) dibiarkan.
  Future<void> _removeOthers(Transaction txn, List<int> keepIds) async {
    final rows = await txn.query(DbTables.locations, columns: ['id']);
    for (final row in rows) {
      final id = row['id'] as int;
      if (keepIds.contains(id)) continue;
      try {
        await txn.delete(DbTables.locations, where: 'id = ?', whereArgs: [id]);
      } on DatabaseException catch (e) {
        AppLogger.info(
          'Lokasi $id masih dipakai cache sesi, tidak dihapus',
          tag: 'lokasi.cache',
          data: e.toString(),
        );
      }
    }
  }

  void _logError(String message, Object error, StackTrace stackTrace) =>
      AppLogger.error(
        message,
        tag: 'lokasi.cache',
        error: error,
        stackTrace: stackTrace,
      );
}
