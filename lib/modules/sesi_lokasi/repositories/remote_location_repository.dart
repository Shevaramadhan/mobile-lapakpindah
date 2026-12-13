import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_location_cache.dart';

class RemoteLocationRepository extends LocationRepository {
  RemoteLocationRepository(this._api, {this.cache});

  final ApiClient _api;
  final SqliteLocationCache? cache;

  @override
  bool get isRemote => true;

  @override
  Future<List<Location>> fetchAll() async {
    try {
      final json = await _api.get('locations') as List<dynamic>;
      final locations = json
          .map((item) => Location.fromMap(item as Map<String, dynamic>))
          .toList();
      replaceInMemory(locations);
      await cache?.replaceAll(locations);
      return List.unmodifiable(locations);
    } on ApiException catch (e) {

      if (e.isNetworkError && cache != null) {
        final cached = await cache!.readAll();
        if (cached.isNotEmpty) {
          replaceInMemory(cached);
          return List.unmodifiable(cached);
        }
      }
      throw LocationException(e.message);
    }
  }

  @override
  Future<Location> add({
    required String name,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    checkRules(name, latitude, longitude);
    final json = await _send(
      () =>
          _api.post('locations', body: _body(name, note, latitude, longitude)),
    );
    return _remember(json);
  }

  @override
  Future<Location> update(
    String id, {
    required String name,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    checkRules(name, latitude, longitude, exceptId: id);
    final json = await _send(
      () => _api.put(
        'locations/$id',
        body: _body(name, note, latitude, longitude),
      ),
    );
    return _remember(json);
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _api.delete('locations/$id');
    } on ApiException catch (e) {

      if (e.statusCode == 409) throw const LocationInUseException();
      throw LocationException(e.message);
    }
    removeFromMemory(id);
    await cache?.deleteById(id);
  }

  static Map<String, Object?> _body(
    String name,
    String? note,
    double? latitude,
    double? longitude,
  ) {
    final cleanNote = note?.trim();
    return {
      'name': name.trim(),
      'note': (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  Future<dynamic> _send(Future<dynamic> Function() request) async {
    try {
      return await request();
    } on ApiException catch (e) {

      final message = e.fieldErrors.isNotEmpty
          ? e.fieldErrors.values.first
          : e.message;
      throw LocationException(message);
    }
  }

  Future<Location> _remember(dynamic json) async {
    final saved = Location.fromMap(json as Map<String, dynamic>);
    upsertInMemory(saved);
    await cache?.upsert(saved);
    return saved;
  }
}
