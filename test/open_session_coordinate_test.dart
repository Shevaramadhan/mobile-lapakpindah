import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/open_session_sheet.dart';
import 'package:lapakpindah/routes/app_routes.dart';

const _noCoordinate = Location(id: 'loc-b', name: 'Area Perkantoran');

/// GPS palsu yang selalu berhasil.
class _FakeGps implements GeolocatorAdapter {
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<Position> getCurrentPosition(LocationSettings settings) async =>
      Position(
        latitude: -0.3051,
        longitude: 100.3694,
        timestamp: DateTime.utc(2026, 12, 1),
        accuracy: 8,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
  @override
  Stream<Position> getPositionStream(LocationSettings settings) =>
      const Stream.empty();
  @override
  Future<bool> openLocationSettings() async => true;
  @override
  Future<bool> openAppSettings() async => true;
}

void main() {
  // ── ViewModel: pengaman kedua ──
  test('buka lapak di lokasi tanpa koordinat ditolak', () async {
    final vm = SessionViewModel(repository: SessionRepository());
    final session = await vm.openSession(
      _noCoordinate,
      DateTime.now().add(const Duration(hours: 2)),
    );
    expect(session, isNull);
    expect(vm.saveError, SessionViewModel.needsCoordinateMessage);
    expect(vm.activeSession, isNull);
  });

  // ── Lembar Buka Lapak: terkunci → tandai koordinat → terbuka ──
  testWidgets('tandai koordinat dari lembar Buka Lapak lalu mulai jualan', (
    tester,
  ) async {
    final sessionVm = SessionViewModel(repository: SessionRepository());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => LocationViewModel(
              repository: LocationRepository(
                initialLocations: const [_noCoordinate],
              ),
              locationService: LocationService(adapter: _FakeGps()),
            ),
          ),
          ChangeNotifierProvider.value(value: sessionVm),
        ],
        child: MaterialApp(
          routes: AppRoutes.routes,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showOpenSessionSheet(context, _noCoordinate),
                child: const Text('buka lembar'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka lembar'));
    await tester.pumpAndSettle();

    // Terkunci: kotak peringatan + tombol Mulai jualan nonaktif
    expect(
      find.textContaining('Koordinat lokasi belum ditandai'),
      findsOneWidget,
    );
    await tester.tap(find.text('Mulai jualan'));
    await tester.pump(const Duration(seconds: 1));
    expect(sessionVm.activeSession, isNull);

    // Tandai koordinat → form Ubah Lokasi → GPS → simpan
    await tester.tap(find.text('Tandai koordinat'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah Lokasi'), findsOneWidget);
    await tester.ensureVisible(find.text('Ambil lokasi saat ini'));
    await tester.tap(find.text('Ambil lokasi saat ini'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Lat -0.30510, Lng 100.36940'), findsOneWidget);
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pump(const Duration(seconds: 1)); // proses simpan
    await tester.pump(const Duration(seconds: 1)); // kembali ke lembar
    await tester.pump(const Duration(seconds: 5)); // SnackBar GPS hilang

    // Kembali ke lembar: peringatan hilang, lapak bisa dibuka
    expect(find.text('Ubah Lokasi'), findsNothing);
    expect(
      find.textContaining('Koordinat lokasi belum ditandai'),
      findsNothing,
    );
    await tester.tap(find.text('Mulai jualan'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(sessionVm.activeSession?.locationId, 'loc-b');
  });
}
