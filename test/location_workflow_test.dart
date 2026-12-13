import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lapakpindah/core/utils/validators.dart';
import 'package:lapakpindah/main.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

void main() {

  test('maxLength: kosong valid, lebih dari batas ditolak', () {
    expect(Validators.maxLength('', 5), isNull);
    expect(Validators.maxLength('abcde', 5), isNull);
    expect(
      Validators.maxLength('abcdef', 5, fieldName: 'Catatan'),
      'Catatan maksimal 5 karakter',
    );
  });

  group('LocationRepository', () {
    test('awal kosong, lalu bertambah setelah add', () async {
      final repository = LocationRepository();
      expect(await repository.fetchAll(), isEmpty);

      final saved = await repository.add(name: '  Pasar Kaget ', note: '');
      expect(saved.name, 'Pasar Kaget');
      expect(saved.note, isNull);
      expect(await repository.fetchAll(), hasLength(1));
    });

    test('nama ganda (beda huruf besar/kecil) ditolak', () async {
      final repository = LocationRepository();
      await repository.add(name: 'Pasar Kaget');
      expect(
        () => repository.add(name: ' PASAR kaget '),
        throwsA(isA<LocationException>()),
      );
    });
  });

  testWidgets('tambah lokasi dari daftar kosong sampai tampil di daftar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      LapakPindahApp(
        locationRepository: LocationRepository(),
        sessionRepository: SessionRepository(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), '081234567890');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.text('Masuk'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.widgetWithText(InkWell, 'Lokasi'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Belum ada lokasi'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tambah Lokasi'), findsOneWidget);

    await tester.tap(find.text('Simpan lokasi'));
    await tester.pump();
    expect(find.text('Nama tempat wajib diisi'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Pasar Kaget');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Lapak sisi timur',
    );
    await tester.tap(find.text('Simpan lokasi'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Tambah Lokasi'), findsNothing);
    expect(find.text('Lokasi "Pasar Kaget" ditambahkan'), findsOneWidget);
    expect(find.text('Lokasi tersimpan (1)'), findsOneWidget);
    expect(find.text('Lapak sisi timur'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextFormField).at(0), 'pasar kaget');
    await tester.tap(find.text('Simpan lokasi'));
    await tester.pump();
    expect(find.text('Nama tempat sudah dipakai lokasi lain'), findsOneWidget);

    expect(find.text('Peta belum tersedia'), findsOneWidget);
    expect(find.text('Ambil lokasi saat ini'), findsOneWidget);
  });
}
