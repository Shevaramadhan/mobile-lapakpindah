import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lapakpindah/core/services/location_service.dart';

class _FakeGeolocatorAdapter implements GeolocatorAdapter {
  _FakeGeolocatorAdapter({
    this.serviceEnabled = true,
    this.initialPermission = LocationPermission.whileInUse,
    this.requestedPermission = LocationPermission.whileInUse,
    this.position,
    this.positionError,
    this.streamPositions = const [],
  });

  bool serviceEnabled;
  LocationPermission initialPermission;
  LocationPermission requestedPermission;
  Position? position;
  Object? positionError;
  List<Position> streamPositions;
  int requestPermissionCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => initialPermission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    return requestedPermission;
  }

  @override
  Future<Position> getCurrentPosition(LocationSettings settings) async {
    if (positionError != null) throw positionError!;
    return position ?? _samplePosition();
  }

  @override
  Stream<Position> getPositionStream(LocationSettings settings) =>
      Stream.fromIterable(streamPositions);

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;
}

Position _samplePosition({
  double lat = -0.3051,
  double lng = 100.3692,
  double acc = 8.5,
}) => Position(
  longitude: lng,
  latitude: lat,
  timestamp: DateTime.utc(2026, 12, 1),
  accuracy: acc,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  test('GPS mati melempar LocationErrorCode.serviceDisabled', () async {
    final service = LocationService(
      adapter: _FakeGeolocatorAdapter(serviceEnabled: false),
    );

    await expectLater(
      service.getCurrentLocation,
      throwsA(
        isA<LocationServiceException>().having(
          (e) => e.code,
          'code',
          LocationErrorCode.serviceDisabled,
        ),
      ),
    );
  });

  test('izin awal denied → meminta izin → jika disetujui mengembalikan koordinat', () async {
    final adapter = _FakeGeolocatorAdapter(
      initialPermission: LocationPermission.denied,
      requestedPermission: LocationPermission.whileInUse,
      position: _samplePosition(lat: -0.9471, lng: 100.3543, acc: 5.0),
    );
    final service = LocationService(adapter: adapter);

    final coords = await service.getCurrentLocation();

    expect(adapter.requestPermissionCalls, 1);
    expect(coords.latitude, -0.9471);
    expect(coords.longitude, 100.3543);
    expect(coords.accuracyMeters, 5.0);
  });

  test('izin tetap ditolak melempar permissionDenied', () async {
    final service = LocationService(
      adapter: _FakeGeolocatorAdapter(
        initialPermission: LocationPermission.denied,
        requestedPermission: LocationPermission.denied,
      ),
    );

    await expectLater(
      service.getCurrentLocation,
      throwsA(
        isA<LocationServiceException>().having(
          (e) => e.code,
          'code',
          LocationErrorCode.permissionDenied,
        ),
      ),
    );
  });

  test('izin ditolak permanen tidak memanggil requestPermission lagi', () async {
    final adapter = _FakeGeolocatorAdapter(
      initialPermission: LocationPermission.deniedForever,
    );
    final service = LocationService(adapter: adapter);

    await expectLater(
      service.getCurrentLocation,
      throwsA(
        isA<LocationServiceException>().having(
          (e) => e.code,
          'code',
          LocationErrorCode.permissionDeniedForever,
        ),
      ),
    );
    expect(adapter.requestPermissionCalls, 0);
  });

  test('timeout GPS diubah menjadi LocationErrorCode.timeout', () async {
    final service = LocationService(
      adapter: _FakeGeolocatorAdapter(
        positionError: TimeoutException('gps timeout'),
      ),
    );

    await expectLater(
      service.getCurrentLocation,
      throwsA(
        isA<LocationServiceException>().having(
          (e) => e.code,
          'code',
          LocationErrorCode.timeout,
        ),
      ),
    );
  });

  test('watchLocation mengalirkan koordinat lewat Stream', () async {
    final service = LocationService(
      adapter: _FakeGeolocatorAdapter(
        streamPositions: [
          _samplePosition(lat: -0.3051, lng: 100.3692),
          _samplePosition(lat: -0.3055, lng: 100.3698),
        ],
      ),
    );

    final items = await service.watchLocation().toList();
    expect(items, hasLength(2));
    expect(items.first.latitude, -0.3051);
    expect(items.last.longitude, 100.3698);
  });
}
