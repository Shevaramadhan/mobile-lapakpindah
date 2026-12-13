import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/routes/app_routes.dart';

const _pasar = Location(
  id: 'loc-a',
  name: 'Pasar Kaget',
  note: 'Sisi timur',
  latitude: -0.3051,
  longitude: 100.3694,
);

/// PopScope form lokasi: Back saat isian sudah diubah harus bertanya dulu.
void main() {
  late LocationRepository repository;

  /// Layar awal dengan tombol pembuka form (Tambah, atau Ubah jika [editing]).
  Future<void> openForm(WidgetTester tester, {Location? editing}) async {
    repository = LocationRepository(initialLocations: [_pasar]);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocationViewModel(repository: repository),
        child: MaterialApp(
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.locationForm,
                  arguments: editing,
                ),
                child: const Text('buka form'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka form'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Tombol Back Android (sistem), bukan panah di AppBar.
  Future<void> pressSystemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('form Tambah yang masih kosong langsung tertutup', (
    tester,
  ) async {
    await openForm(tester);
    expect(find.text('Tambah Lokasi'), findsOneWidget);

    await pressSystemBack(tester);

    expect(find.text('Buang perubahan?'), findsNothing);
    expect(find.text('Tambah Lokasi'), findsNothing);
    expect(find.text('buka form'), findsOneWidget);
  });

  testWidgets('form Tambah yang sudah diisi bertanya dulu sebelum keluar', (
    tester,
  ) async {
    await openForm(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'Taman Kota');
    await tester.pump();

    // Back pertama → dialog; pilih "Lanjut mengisi" → isian tetap ada
    await pressSystemBack(tester);
    expect(find.text('Buang perubahan?'), findsOneWidget);
    expect(find.text('Lokasi baru belum disimpan.'), findsOneWidget);

    await tester.tap(find.text('Lanjut mengisi'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tambah Lokasi'), findsOneWidget);
    expect(find.text('Taman Kota'), findsOneWidget);

    // Panah kembali di AppBar → dialog lagi; pilih "Buang"
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Buang'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Tambah Lokasi'), findsNothing);
    expect(find.text('buka form'), findsOneWidget);
    // Lokasi tidak ikut tersimpan
    expect(repository.findById('loc-a'), isNotNull);
    expect(repository.isNameTaken('Taman Kota'), isFalse);
  });

  testWidgets('form Ubah tanpa perubahan langsung tertutup', (tester) async {
    await openForm(tester, editing: _pasar);
    expect(find.text('Ubah Lokasi'), findsOneWidget);

    await pressSystemBack(tester);

    expect(find.text('Buang perubahan?'), findsNothing);
    expect(find.text('Ubah Lokasi'), findsNothing);
  });

  testWidgets('form Ubah yang catatannya diganti bertanya dulu', (
    tester,
  ) async {
    await openForm(tester, editing: _pasar);
    await tester.enterText(find.byType(TextFormField).at(1), 'Sisi barat');
    await tester.pump();

    await pressSystemBack(tester);
    expect(find.text('Buang perubahan?'), findsOneWidget);
    expect(find.text('Perubahan lokasi belum disimpan.'), findsOneWidget);

    await tester.tap(find.text('Buang'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Ubah Lokasi'), findsNothing);
    // Data lama tidak berubah
    expect(repository.findById('loc-a')?.note, 'Sisi timur');
  });

  testWidgets('simpan tetap menutup form tanpa dialog', (tester) async {
    await openForm(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'Taman Kota');
    await tester.pump();

    await tester.tap(find.text('Simpan lokasi'));
    await tester.pump(const Duration(seconds: 1)); // proses simpan
    await tester.pump(const Duration(seconds: 1)); // kembali ke layar awal

    expect(find.text('Buang perubahan?'), findsNothing);
    expect(find.text('Tambah Lokasi'), findsNothing);
    expect(repository.isNameTaken('Taman Kota'), isTrue);
  });
}
