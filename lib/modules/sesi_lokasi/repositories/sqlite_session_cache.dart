import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/database/db_schema.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';

/// Salinan sesi jualan dari server di tabel SQLite `sales_sessions`, memakai
/// Singleton [DbHelper] (materi: Flutter SQLite Architecture).
///
/// Dipakai [RemoteSessionRepository] agar riwayat sesi dan lapak yang sedang
/// buka tetap terbaca saat internet putus di lapangan (NFR-01). Cache hanya
/// untuk membaca; buka, tutup, dan koreksi jam tetap butuh server.
///
/// Aturan menulis cache:
/// - Baris sesi tidak pernah dihapus: cache pengeluaran dan penjualan
///   (`ON DELETE CASCADE`) ikut terhapus jika sesinya dihapus. Baris
///   diperbarui satu per satu (update, atau insert jika belum ada).
/// - Kolom `limit_notified` dan `break_even_notified` milik Modul 2/3,
///   jadi tidak pernah ditimpa.
/// - Tabel ini juga diisi cache Modul 2, jadi aturan "satu sesi aktif"
///   (`uq_one_active_session`) dijaga sebelum menandai sesi sebagai aktif.
class SqliteSessionCache {
  SqliteSessionCache({DbHelper? dbHelper})
    : _dbHelper = dbHelper ?? DbHelper.instance;

  final DbHelper _dbHelper;

  /// Pemilik baris cache: pengguna lokal yang sama dengan cache modul lain.
  static const int _localUserId = 1;

  /// Menyamakan cache dengan daftar sesi terbaru dari server.
  /// [locationNames]: nama lokasi per id, untuk baris lokasi pengganti jika
  /// lokasinya belum ada di cache (foreign key `location_id`).
  Future<void> saveAll(
    List<SalesSession> sessions, {
    Map<String, String> locationNames = const {},
  }) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureLocalUser(txn);
        // Server adalah sumber kebenaran: sesi aktif lain di cache sudah usang.
        SalesSession? active;
        for (final session in sessions) {
          if (session.isActive) active = session;
        }
        await _finishOtherActive(txn, exceptId: _idOf(active));
        for (final session in sessions) {
          await _save(txn, session, locationNames[session.locationId]);
        }
      });
    } catch (e, st) {
      _logError('Gagal menyinkronkan cache sesi', e, st);
    }
  }

  /// Menyimpan satu sesi (setelah buka/tutup/koreksi berhasil di server).
  Future<void> save(SalesSession session, {String? locationName}) async {
    if (kIsWeb) return;
    try {
      final db = await _dbHelper.database;
      await db.transaction((txn) async {
        await _ensureLocalUser(txn);
        if (session.isActive) {
          await _finishOtherActive(txn, exceptId: _idOf(session));
        }
        await _save(txn, session, locationName);
      });
    } catch (e, st) {
      _logError('Gagal menyimpan cache sesi', e, st);
    }
  }

  /// Semua sesi tersimpan, yang terbaru di atas (dipakai saat offline).
  Future<List<SalesSession>> readAll() async {
    if (kIsWeb) return const [];
    try {
      final db = await _dbHelper.database;
      final rows = await db.query(
        DbTables.salesSessions,
        columns: [
          'id',
          'location_id',
          'opened_at',
          'planned_close_at',
          'closed_at',
          'status',
        ],
        where: 'user_id = ?',
        whereArgs: [_localUserId],
        orderBy: 'opened_at DESC, id DESC',
      );
      return rows.map(_fromRow).toList();
    } catch (e, st) {
      _logError('Gagal membaca cache sesi', e, st);
      return const [];
    }
  }

  // ── Bagian dalam ──

  static int? _idOf(SalesSession? session) =>
      session == null ? null : int.tryParse(session.id);

  static String _iso(DateTime time) => time.toUtc().toIso8601String();

  /// Baris SQLite → [SalesSession]. Baris "selesai" tanpa jam tutup (bisa
  /// dibuat cache Modul 2) memakai rencana jam tutup agar tidak terbaca aktif.
  static SalesSession _fromRow(Map<String, Object?> row) {
    final planned = DateTime.parse(row['planned_close_at'] as String).toLocal();
    final closedAt = row['closed_at'] as String?;
    final finished = row['status'] == 'selesai';
    return SalesSession(
      id: row['id'].toString(),
      locationId: row['location_id'].toString(),
      openTime: DateTime.parse(row['opened_at'] as String).toLocal(),
      plannedCloseTime: planned,
      closeTime: closedAt != null
          ? DateTime.parse(closedAt).toLocal()
          : (finished ? planned : null),
    );
  }

  /// Kolom `user_id` wajib merujuk ke `users` (foreign key aktif).
  Future<void> _ensureLocalUser(Transaction txn) => txn.insert(DbTables.users, {
    'id': _localUserId,
    'display_name': 'Pengguna Lokal',
    'phone': 'cache-$_localUserId',
    'pin_hash': '',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  /// Menandai sesi aktif lain sebagai selesai (hanya boleh ada satu).
  Future<void> _finishOtherActive(Transaction txn, {int? exceptId}) =>
      txn.update(
        DbTables.salesSessions,
        {'status': 'selesai'},
        where: exceptId == null
            ? "user_id = ? AND status = 'aktif'"
            : "user_id = ? AND status = 'aktif' AND id != ?",
        whereArgs: exceptId == null ? [_localUserId] : [_localUserId, exceptId],
      );

  /// Update jika baris sudah ada, insert jika belum (tanpa menghapus baris).
  Future<void> _save(
    Transaction txn,
    SalesSession session,
    String? locationName,
  ) async {
    final id = int.tryParse(session.id);
    final locationId = int.tryParse(session.locationId);
    if (id == null || locationId == null) return;

    // Lokasi pengganti jika cache lokasi belum punya baris ini; nama
    // sebenarnya ditulis SqliteLocationCache saat daftar lokasi dimuat.
    await txn.insert(DbTables.locations, {
      'id': locationId,
      'user_id': _localUserId,
      'name': (locationName == null || locationName.isEmpty)
          ? 'Lokasi #$locationId'
          : locationName,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    final values = {
      'location_id': locationId,
      'opened_at': _iso(session.openTime),
      'planned_close_at': _iso(session.plannedCloseTime),
      'closed_at': session.closeTime == null ? null : _iso(session.closeTime!),
      'status': session.isActive ? 'aktif' : 'selesai',
    };
    final changed = await txn.update(
      DbTables.salesSessions,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (changed == 0) {
      await txn.insert(DbTables.salesSessions, {
        'id': id,
        'user_id': _localUserId,
        ...values,
      });
    }
  }

  void _logError(String message, Object error, StackTrace stackTrace) =>
      AppLogger.error(
        message,
        tag: 'sesi.cache',
        error: error,
        stackTrace: stackTrace,
      );
}
