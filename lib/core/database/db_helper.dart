import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:lapakpindah/core/database/db_schema.dart';

/// Pengelola koneksi SQLite lokal dengan pola Singleton (materi: Flutter SQLite Architecture).
///
/// Hanya ada satu instance koneksi terbuka selama aplikasi berjalan agar tidak
/// terjadi *database lock* saat beberapa modul mengakses penyimpanan secara bersamaan.
///
/// Contoh pemakaian di Repository:
/// ```dart
/// final db = await DbHelper.instance.database;
/// final rows = await db.query(DbTables.locations);
/// ```
class DbHelper {
  DbHelper._internal();

  static final DbHelper instance = DbHelper._internal();

  factory DbHelper() => instance;

  Database? _database;

  /// Mengembalikan koneksi [Database] yang aktif, atau membukanya jika belum ada.
  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, DbSchema.dbFileName);
    return openDatabase(
      dbPath,
      version: DbSchema.version,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    for (final statement in DbSchema.createStatements) {
      batch.execute(statement);
    }
    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final batch = db.batch();
      for (final statement in DbSchema.v2MigrationStatements) {
        batch.execute(statement);
      }
      await batch.commit(noResult: true);
    }
  }

  /// Membuka database SQLite di memori (khusus unit test agar tidak menulis ke disk).
  @visibleForTesting
  Future<Database> openInMemoryForTest(DatabaseFactory factory) async {
    await closeAndReset();
    _database = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: DbSchema.version,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return _database!;
  }

  /// Menutup koneksi database aktif dan mereset cache singleton.
  Future<void> closeAndReset() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
