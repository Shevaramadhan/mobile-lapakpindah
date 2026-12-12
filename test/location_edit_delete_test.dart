import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/routes/app_routes.dart';

const _pasar = Location(
  id: 'loc-a',
  name: 'Pasar Kaget',
  note: 'Sisi timur',
  latitude: -0.3051,
  longitude: 100.3694,
);
const _kantor = Location(id: 'loc-b', name: 'Area Perkantoran');

/// Sesi selesai kemarin di [locationId].
SalesSession _pastSession(String locationId) {
  final open = DateTime.now().subtract(const Duration(days: 1));
  return SalesSession(
    id: 'sesi-$locationId',
    locationId: locationId,
    openTime: open,
    plannedCloseTime: open.add(const Duration(hours: 3)),
    closeTime: open.add(const Duration(hours: 3)),
  );
}

void main() {
  // ── Repository: Update & Delete ──
  group('LocationRepository update & delete', () {
    test('update mengganti isi tetapi id tetap', () async {
      final repository = LocationRepository(initialLocations: [_pasar]);
      final updated = await repository.update(
        'loc-a',
        name: ' Pasar Kaget Minggu ',
        note: '',
        latitude: -0.31,
        longitude: 100.37,
      );
      expect(updated.id, 'loc-a');
      expect(updated.name, 'Pasar Kaget Minggu');
      expect(updated.note, isNull);
      expect(repository.findById('loc-a')?.latitude, -0.31);
    });

    test('nama sendiri boleh dipakai lagi, nama lokasi lain ditolak', () async {
      final repository = LocationRepository(
        initialLocations: [_pasar, _kantor],
      );
      // Hanya ganti huruf besar/kecil nama sendiri → boleh
      await repository.update('loc-a', name: 'PASAR KAGET');
      expect(repository.isNameTaken('pasar kaget', exceptId: 'loc-a'), isFalse);
      // Memakai nama lokasi lain → ditolak
      expect(
        () => repository.update('loc-a', name: 'area perkantoran'),
        throwsA(isA<LocationException>()),
      );
    });

    test('delete menghapus; id tidak dikenal ditolak', () async {
      final repository = LocationRepository(initialLocations: [_pasar]);
      await repository.delete('loc-a');
      expect(await repository.fetchAll(), isEmpty);
      expect(
        () => repository.delete('loc-a'),
        throwsA(isA<LocationException>()),
      );
    });
  });

  // ── ViewModel: aturan hapus (lokasi bersesi tidak boleh dihapus) ──
  group('Hapus lokasi', () {
    test('ditolak jika lokasi sudah punya sesi', () async {
      final vm = LocationViewModel(
        repository: LocationRepository(initialLocations: [_pasar]),
      );
      final deleted = await vm.deleteLocation(_pasar, hasSessionHistory: true);
      expect(deleted, isFalse);
      expect(vm.deleteError, contains('tidak dapat dihapus'));
      expect(vm.findById('loc-a'), isNotNull);
    });

    test('berhasil jika belum punya sesi', () async {
      final vm = LocationViewModel(
        repository: LocationRepository(initialLocations: [_pasar]),
      );
      expect(await vm.deleteLocation(_pasar, hasSessionHistory: false), isTrue);
      expect(vm.findById('loc-a'), isNull);
    });

    test('hasSessionsAt membaca sesi dari repository', () async {
      final vm = SessionViewModel(
        repository: SessionRepository(initialSessions: [_pastSession('loc-a')]),
      );
      expect(await vm.hasSessionsAt('loc-a'), isTrue);
      expect(await vm.hasSessionsAt('loc-b'), isFalse);
    });
  });

  // ── Widget: Detail Lokasi → Ubah / Hapus ──
  Future<void> pumpApp(
    WidgetTester tester, {
    required Location location,
    List<SalesSession> sessions = const [],
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => LocationViewModel(
              repository: LocationRepository(
                initialLocations: [location, _kantor],
              ),
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => SessionViewModel(
              repository: SessionRepository(initialSessions: sessions),
            ),
          ),
        ],
        child: MaterialApp(
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          // Layar awal sederhana sebagai pengganti Daftar Lokasi
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.locationDetail,
                  arguments: location,
                ),
                child: const Text('buka detail'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka detail'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Ubah lokasi: form terisi data lama, Detail ikut berubah', (
    tester,
  ) async {
    await pumpApp(tester, location: _pasar);
    expect(find.text('Detail Lokasi'), findsOneWidget);

    await tester.tap(find.byTooltip('Ubah lokasi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Form mode Ubah: judul, isian, dan koordinat lama terisi
    expect(find.text('Ubah Lokasi'), findsOneWidget);
    expect(find.text('Pasar Kaget'), findsOneWidget);
    expect(find.text('Sisi timur'), findsOneWidget);
    expect(find.text('Lat -0.30510, Lng 100.36940'), findsOneWidget);

    // Nama lokasi lain ditolak
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Area Perkantoran',
    );
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pump();
    expect(find.text('Nama tempat sudah dipakai lokasi lain'), findsOneWidget);

    // Nama baru → simpan → kembali ke Detail dengan nama baru
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Pasar Kaget Minggu',
    );
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pump(const Duration(seconds: 1)); // proses simpan
    await tester.pump(const Duration(seconds: 1)); // kembali ke Detail

    expect(find.text('Detail Lokasi'), findsOneWidget);
    expect(find.text('Pasar Kaget Minggu'), findsOneWidget);
    expect(find.text('Perubahan lokasi disimpan'), findsOneWidget);
  });

  testWidgets('Hapus lokasi tanpa sesi: konfirmasi lalu kembali', (
    tester,
  ) async {
    await pumpApp(tester, location: _pasar);

    await tester.tap(find.byTooltip('Hapus lokasi'));
    await tester.pump(const Duration(seconds: 1)); // cek sesi + dialog
    expect(find.text('Hapus lokasi?'), findsOneWidget);

    // Batal → tetap di Detail
    await tester.tap(find.text('Batal'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Detail Lokasi'), findsOneWidget);

    // Hapus → kembali ke layar sebelumnya + SnackBar
    await tester.tap(find.byTooltip('Hapus lokasi'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Hapus'));
    await tester.pump(const Duration(seconds: 1)); // proses hapus
    await tester.pump(const Duration(seconds: 1)); // kembali

    expect(find.text('Detail Lokasi'), findsNothing);
    expect(find.text('Lokasi "Pasar Kaget" dihapus'), findsOneWidget);
  });

  testWidgets('Hapus lokasi yang punya sesi: ditolak dengan penjelasan', (
    tester,
  ) async {
    await pumpApp(tester, location: _pasar, sessions: [_pastSession('loc-a')]);

    await tester.tap(find.byTooltip('Hapus lokasi'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Lokasi tidak dapat dihapus'), findsOneWidget);
    expect(find.text('Hapus lokasi?'), findsNothing);
    await tester.tap(find.text('Mengerti'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Detail Lokasi'), findsOneWidget);
  });
}
