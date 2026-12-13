import 'dart:async';

import 'package:geolocator/geolocator.dart';

class LocationCoordinates {
  final double latitude;
  final double longitude;
  final double? accuracyMeters;

  const LocationCoordinates({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocationCoordinates &&
          latitude == other.latitude &&
          longitude == other.longitude &&
          accuracyMeters == other.accuracyMeters;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyMeters);

  @override
  String toString() =>
      'LocationCoordinates(lat: $latitude, lng: $longitude, acc: $accuracyMeters)';
}

enum LocationErrorCode {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
  unknown,
}

class LocationServiceException implements Exception {
  final LocationErrorCode code;
  final String message;

  const LocationServiceException(this.code, this.message);

  @override
  String toString() => message;
}

abstract class GeolocatorAdapter {
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Future<Position> getCurrentPosition(LocationSettings settings);
  Stream<Position> getPositionStream(LocationSettings settings);
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
}

class DefaultGeolocatorAdapter implements GeolocatorAdapter {
  const DefaultGeolocatorAdapter();

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<Position> getCurrentPosition(LocationSettings settings) =>
      Geolocator.getCurrentPosition(locationSettings: settings);

  @override
  Stream<Position> getPositionStream(LocationSettings settings) =>
      Geolocator.getPositionStream(locationSettings: settings);

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

class LocationService {
  const LocationService({GeolocatorAdapter? adapter})
    : _adapter = adapter ?? const DefaultGeolocatorAdapter();

  final GeolocatorAdapter _adapter;

  Future<void> ensureLocationAccess() async {
    final serviceEnabled = await _adapter.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationServiceException(
        LocationErrorCode.serviceDisabled,
        'Layanan GPS nonaktif. Nyalakan GPS perangkat terlebih dahulu.',
      );
    }

    var permission = await _adapter.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _adapter.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationServiceException(
        LocationErrorCode.permissionDenied,
        'Izin lokasi ditolak. Izinkan akses lokasi agar titik lapak dapat diambil.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationServiceException(
        LocationErrorCode.permissionDeniedForever,
        'Izin lokasi ditolak permanen. Buka Pengaturan aplikasi untuk mengaktifkannya.',
      );
    }
  }

  Future<LocationCoordinates> getCurrentLocation({
    Duration timeout = const Duration(seconds: 15),
    LocationAccuracy accuracy = LocationAccuracy.high,
  }) async {
    await ensureLocationAccess();

    try {
      final position = await _adapter.getCurrentPosition(
        LocationSettings(accuracy: accuracy, timeLimit: timeout),
      );
      return LocationCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );
    } on TimeoutException {
      throw const LocationServiceException(
        LocationErrorCode.timeout,
        'Waktu pengambilan GPS habis. Pastikan kamu berada di area terbuka lalu coba lagi.',
      );
    } on LocationServiceException {
      rethrow;
    } catch (_) {
      throw const LocationServiceException(
        LocationErrorCode.unknown,
        'Gagal mengambil lokasi perangkat. Silakan coba lagi.',
      );
    }
  }

  Stream<LocationCoordinates> watchLocation({
    int distanceFilterMeters = 10,
    LocationAccuracy accuracy = LocationAccuracy.high,
  }) async* {
    await ensureLocationAccess();
    yield* _adapter
        .getPositionStream(
          LocationSettings(
            accuracy: accuracy,
            distanceFilter: distanceFilterMeters,
          ),
        )
        .map(
          (position) => LocationCoordinates(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracyMeters: position.accuracy,
          ),
        );
  }

  Future<bool> openLocationSettings() => _adapter.openLocationSettings();

  Future<bool> openAppSettings() => _adapter.openAppSettings();
}
