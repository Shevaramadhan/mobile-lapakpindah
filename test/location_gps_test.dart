import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_form_screen.dart';

/// GPS palsu: hasilnya diatur dari test, tanpa perangkat sungguhan.
class _FakeGeolocatorAdapter implements GeolocatorAdapter {
  _FakeGeolocatorAdapter({
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
    this.positionError,
  });

  bool serviceEnabled;
  LocationPermission permission;
  Object? positionError;
  int openAppSettingsCalls = 0;
  int openLocationSettingsCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position> getCurrentPosition(LocationSettings settings) async {
    if (positionError != null) throw positionError!;
    return Position(
      latitude: -0.3051,
      longitude: 100.3692,
      timestamp: DateTime.utc(2026, 12, 1),
      accuracy: 8,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  @override
  Stream<Position> getPositionStream(LocationSettings settings) =>
      const Stream.empty();

  @override
  Future<bool> openLocationSettings() async {
    openLocationSettingsCalls++;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls++;
    return true;
  }
}

LocationViewModel _viewModel(
  _FakeGeolocatorAdapter gps, {
  LocationRepository? repository,
}) => LocationViewModel(
  repository: repository ?? LocationRepository(),
  locationService: LocationService(adapter: gps),
);

void main() {
  // ── Repository: koordinat tersimpan bersama lokasi ──
  group('LocationRepository koordinat', () {
    test('lat/lng ikut tersimpan', () async {
      final repository = LocationRepository();
      final saved = await repository.add(
        name: 'Pasar Kaget',
        latitude: -0.3051,
        longitude: 100.3692,
      );
      expect(saved.hasCoordinate, isTrue);
      expect(saved.latitude, -0.3051);
    });

    test('koordinat tidak berpasangan ditolak', () {
      expect(
        () => LocationRepository().add(name: 'Pasar Kaget', latitude: -0.3),
        throwsA(isA<LocationException>()),
      );
    });
  });

  // ── ViewModel: ambil koordinat GPS (FR-02) ──
  group('LocationViewModel.takeCurrentLocation', () {
    test('berhasil: koordinat tersimpan saat lokasi disimpan', () async {
      final repository = LocationRepository();
      final vm = _viewModel(_FakeGeolocatorAdapter(), repository: repository);

      expect(await vm.takeCurrentLocation(), isTrue);
      expect(vm.isLocating, isFalse);
      expect(vm.pickedCoordinates?.latitude, -0.3051);
      expect(vm.locationError, isNull);

      final saved = await vm.addLocation('Pasar Kaget', '');
      expect(saved?.latitude, -0.3051);
      expect(saved?.longitude, 100.3692);
    });

    test('tanpa koordinat: lokasi tetap bisa disimpan', () async {
      final vm = _viewModel(_FakeGeolocatorAdapter());
      final saved = await vm.addLocation('Pasar Kaget', '');
      expect(saved?.hasCoordinate, isFalse);
    });

    final failures = {
      'GPS mati': (
        _FakeGeolocatorAdapter(serviceEnabled: false),
        LocationErrorCode.serviceDisabled,
      ),
      'izin ditolak': (
        _FakeGeolocatorAdapter(permission: LocationPermission.denied),
        LocationErrorCode.permissionDenied,
      ),
      'izin ditolak permanen': (
        _FakeGeolocatorAdapter(permission: LocationPermission.deniedForever),
        LocationErrorCode.permissionDeniedForever,
      ),
      'waktu habis': (
        _FakeGeolocatorAdapter(positionError: TimeoutException('gps')),
        LocationErrorCode.timeout,
      ),
    };
    failures.forEach((label, failure) {
      test('gagal ($label): error tersimpan, loading berhenti', () async {
        final vm = _viewModel(failure.$1);

        expect(await vm.takeCurrentLocation(), isFalse);
        expect(vm.isLocating, isFalse);
        expect(vm.pickedCoordinates, isNull);
        expect(vm.locationError?.code, failure.$2);
      });
    });

    test('resetForm mengosongkan koordinat dan error', () async {
      final vm = _viewModel(_FakeGeolocatorAdapter());
      await vm.takeCurrentLocation();
      vm.resetForm();
      expect(vm.pickedCoordinates, isNull);
      expect(vm.locationError, isNull);
      expect(vm.saveError, isNull);
    });
  });

  // ── Widget: tombol GPS di form Tambah Lokasi ──
  Future<LocationViewModel> pumpForm(
    WidgetTester tester,
    _FakeGeolocatorAdapter gps,
  ) async {
    final vm = _viewModel(gps);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: const MaterialApp(home: LocationFormScreen()),
      ),
    );
    await tester.pump(); // resetForm setelah frame pertama
    return vm;
  }

  Future<void> tapTakeLocation(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Ambil lokasi saat ini'));
    await tester.pump();
    await tester.tap(find.text('Ambil lokasi saat ini'));
    await tester.pump(); // proses GPS selesai
    await tester.pump(); // SnackBar mulai muncul
    await tester.pump(const Duration(seconds: 1)); // animasi SnackBar selesai
  }

  testWidgets('ambil koordinat → peta & angka koordinat tampil', (
    tester,
  ) async {
    await pumpForm(tester, _FakeGeolocatorAdapter());
    expect(find.text('Peta belum tersedia'), findsOneWidget);
    expect(find.byType(LocationMap), findsNothing);

    await tapTakeLocation(tester);

    expect(find.byType(LocationMap), findsOneWidget);
    expect(find.text('Lat -0.30510, Lng 100.36920'), findsOneWidget);
    expect(find.text('Ambil ulang lokasi'), findsOneWidget);
    expect(find.text('Koordinat lokasi berhasil diambil'), findsOneWidget);
  });

  testWidgets('izin ditolak permanen → tombol Buka Pengaturan', (tester) async {
    final gps = _FakeGeolocatorAdapter(
      permission: LocationPermission.deniedForever,
    );
    await pumpForm(tester, gps);

    await tapTakeLocation(tester);

    expect(find.textContaining('ditolak permanen'), findsOneWidget);
    expect(find.byType(LocationMap), findsNothing);
    await tester.tap(find.text('Buka Pengaturan'));
    await tester.pump();
    expect(gps.openAppSettingsCalls, 1);
  });

  testWidgets('GPS mati → tombol Pengaturan membuka pengaturan lokasi', (
    tester,
  ) async {
    final gps = _FakeGeolocatorAdapter(serviceEnabled: false);
    await pumpForm(tester, gps);

    await tapTakeLocation(tester);

    expect(find.textContaining('Layanan GPS nonaktif'), findsOneWidget);
    await tester.tap(find.text('Pengaturan'));
    await tester.pump();
    expect(gps.openLocationSettingsCalls, 1);
  });

  testWidgets('waktu habis → tombol Coba lagi', (tester) async {
    await pumpForm(
      tester,
      _FakeGeolocatorAdapter(positionError: TimeoutException('gps')),
    );

    await tapTakeLocation(tester);

    expect(find.textContaining('Waktu pengambilan GPS habis'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });
}
