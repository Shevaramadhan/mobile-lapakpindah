import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/database/db_schema.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    await DbHelper.instance.closeAndReset();
  });

  test('DbHelper menerapkan pola Singleton (hanya satu instance)', () {
    expect(identical(DbHelper(), DbHelper.instance), isTrue);
  });

  test('semua 10 tabel dan PRAGMA foreign_keys aktif saat DB dibuat', () async {
    final db = await DbHelper.instance.openInMemoryForTest(databaseFactoryFfi);

    final fk = await db.rawQuery('PRAGMA foreign_keys');
    expect(fk.first.values.first, 1);

    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = rows.map((r) => r['name'] as String).toSet();

    for (final table in DbTables.all) {
      expect(names.contains(table), isTrue, reason: 'Tabel $table harus ada');
    }
  });

  test(
    'aturan DB: satu pengguna hanya boleh punya satu sesi aktif (NFR-05)',
    () async {
      final db = await DbHelper.instance.openInMemoryForTest(
        databaseFactoryFfi,
      );

      final userId = await db.insert(DbTables.users, {
        'display_name': 'Bang Radit',
        'phone': '081234567890',
        'email': 'radit@gmail.com',
        'pin_hash': 'hash',
      });
      final locationId = await db.insert(DbTables.locations, {
        'user_id': userId,
        'name': 'CFD Jam Gadang',
      });

      // Sesi selesai boleh lebih dari satu.
      await db.insert(DbTables.salesSessions, {
        'user_id': userId,
        'location_id': locationId,
        'opened_at': '2026-11-16T01:00:00.000Z',
        'planned_close_at': '2026-11-16T07:00:00.000Z',
        'closed_at': '2026-11-16T07:15:00.000Z',
        'status': 'selesai',
      });
      await db.insert(DbTables.salesSessions, {
        'user_id': userId,
        'location_id': locationId,
        'opened_at': '2026-11-17T01:00:00.000Z',
        'planned_close_at': '2026-11-17T07:00:00.000Z',
        'closed_at': '2026-11-17T07:10:00.000Z',
        'status': 'selesai',
      });

      // Sesi aktif pertama berhasil.
      await db.insert(DbTables.salesSessions, {
        'user_id': userId,
        'location_id': locationId,
        'opened_at': '2026-11-18T01:00:00.000Z',
        'planned_close_at': '2026-11-18T07:00:00.000Z',
        'status': 'aktif',
      });

      // Sesi aktif kedua untuk user yang sama wajib ditolak SQLite.
      await expectLater(
        () => db.insert(DbTables.salesSessions, {
          'user_id': userId,
          'location_id': locationId,
          'opened_at': '2026-11-18T02:00:00.000Z',
          'planned_close_at': '2026-11-18T08:00:00.000Z',
          'status': 'aktif',
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test(
    'aturan DB: lokasi yang sudah punya sesi tidak bisa dihapus (RESTRICT)',
    () async {
      final db = await DbHelper.instance.openInMemoryForTest(
        databaseFactoryFfi,
      );

      final userId = await db.insert(DbTables.users, {
        'display_name': 'Bang Radit',
        'phone': '081234567890',
        'pin_hash': 'hash',
      });
      final locationId = await db.insert(DbTables.locations, {
        'user_id': userId,
        'name': 'Alun-alun',
      });
      await db.insert(DbTables.salesSessions, {
        'user_id': userId,
        'location_id': locationId,
        'opened_at': '2026-11-18T01:00:00.000Z',
        'planned_close_at': '2026-11-18T07:00:00.000Z',
        'status': 'selesai',
      });

      await expectLater(
        () => db.delete(
          DbTables.locations,
          where: 'id = ?',
          whereArgs: [locationId],
        ),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test(
    'skema v2 menyediakan tabel cache remote Modul 3 (products, prices, sales)',
    () async {
      final db = await DbHelper.instance.openInMemoryForTest(
        databaseFactoryFfi,
      );

      await db.insert(DbTables.remoteProducts, {
        'id': 1,
        'name': 'Es Teh',
        'selling_price': 5000,
        'is_active': 1,
      });
      await db.insert(DbTables.remoteLocationPrices, {
        'id': 1,
        'product_id': 1,
        'location_id': '4',
        'price': 6000,
      });
      await db.insert(DbTables.remoteSales, {
        'id': 1,
        'session_id': '8',
        'product_id': 1,
        'quantity': 2,
        'unit_price': 6000,
        'recorded_at': '2026-12-13T13:20:00.000Z',
      });

      expect((await db.query(DbTables.remoteProducts)).length, 1);
      expect((await db.query(DbTables.remoteLocationPrices)).length, 1);
      expect((await db.query(DbTables.remoteSales)).length, 1);
    },
  );
}
