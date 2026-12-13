import 'package:flutter/foundation.dart' show protected;
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/remote_location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_location_cache.dart';

class LocationException implements Exception {
  final String message;
  const LocationException(this.message);

  @override
  String toString() => message;
}

class LocationInUseException extends LocationException {
  const LocationInUseException()
    : super('Lokasi sudah punya riwayat sesi jualan.');
}

class LocationRepository {
  LocationRepository({List<Location> initialLocations = const []})
    : _locations = List.of(initialLocations);

  factory LocationRepository.auto({
    List<Location> initialLocations = const [],
    ApiClient? api,
    DbHelper? dbHelper,
  }) {
    final client = api ?? ApiClient.shared;
    if (client != null) {
      return RemoteLocationRepository(
        client,
        cache: SqliteLocationCache(dbHelper: dbHelper),
      );
    }
    return LocationRepository(initialLocations: initialLocations);
  }

  bool get isRemote => false;

  final List<Location> _locations;

  Future<List<Location>> fetchAll() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.unmodifiable(_locations);
  }

  Location? findById(String id) {
    for (final location in _locations) {
      if (location.id == id) return location;
    }
    return null;
  }

  bool isNameTaken(String name, {String? exceptId}) {
    final key = _normalize(name);
    return _locations.any(
      (location) => location.id != exceptId && _normalize(location.name) == key,
    );
  }

  Future<Location> add({
    required String name,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    checkRules(name, latitude, longitude);

    final location = Location(

      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      note: _cleanNote(note),
      latitude: latitude,
      longitude: longitude,
    );
    _locations.add(location);
    return location;
  }

  Future<Location> update(
    String id, {
    required String name,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    final index = _indexOf(id);
    checkRules(name, latitude, longitude, exceptId: id);

    final location = Location(
      id: id,
      name: name.trim(),
      note: _cleanNote(note),
      latitude: latitude,
      longitude: longitude,
    );
    _locations[index] = location;
    return location;
  }

  Future<void> delete(String id) async {
    await Future.delayed(const Duration(milliseconds: 300));
    _locations.removeAt(_indexOf(id));
  }

  @protected
  void replaceInMemory(List<Location> locations) {
    _locations
      ..clear()
      ..addAll(locations);
  }

  @protected
  void upsertInMemory(Location location) {
    final index = _locations.indexWhere((l) => l.id == location.id);
    if (index < 0) {
      _locations.add(location);
    } else {
      _locations[index] = location;
    }
  }

  @protected
  void removeFromMemory(String id) =>
      _locations.removeWhere((location) => location.id == id);

  @protected
  void checkRules(
    String name,
    double? latitude,
    double? longitude, {
    String? exceptId,
  }) {
    if (name.trim().isEmpty) {
      throw const LocationException('Nama tempat wajib diisi');
    }
    if ((latitude == null) != (longitude == null)) {
      throw const LocationException('Koordinat lokasi tidak lengkap.');
    }
    if (isNameTaken(name, exceptId: exceptId)) {
      throw LocationException('Nama lokasi "${name.trim()}" sudah ada.');
    }
  }

  int _indexOf(String id) {
    final index = _locations.indexWhere((location) => location.id == id);
    if (index < 0) throw const LocationException('Lokasi tidak ditemukan.');
    return index;
  }

  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String _normalize(String name) => name.trim().toLowerCase();
}
