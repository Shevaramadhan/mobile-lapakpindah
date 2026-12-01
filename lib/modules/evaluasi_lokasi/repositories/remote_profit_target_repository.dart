import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/validators.dart';
import '../../sesi_lokasi/models/location.dart';
import '../models/profit_target.dart';
import 'profit_target_repository.dart';
import 'sqlite_profit_target_cache.dart';

/// Implementasi [ProfitTargetRepository] berbasis REST API + cache SQLite (FR-18).
///
/// Endpoint sesuai `docs/api/kontrak-api.md`:
/// - `GET /profit-targets`
/// - `POST /profit-targets`
/// - `PUT /profit-targets/:id`
/// - `DELETE /profit-targets/:id`
class RemoteProfitTargetRepository extends ProfitTargetRepository {
  RemoteProfitTargetRepository(this._api, {this.cache});

  final ApiClient _api;
  final SqliteProfitTargetCache? cache;
  final Map<String, ProfitTarget> _byLocation = {};

  @override
  bool get isRemote => true;

  @override
  Future<List<Location>> fetchLocations() async {
    final json = await _api.get('locations') as List<dynamic>;
    return json.map((item) {
      final map = item as Map<String, dynamic>;
      return Location(
        id: map['id'].toString(),
        name: map['name'] as String,
        note: map['note'] as String?,
        latitude: (map['latitude'] as num?)?.toDouble(),
        longitude: (map['longitude'] as num?)?.toDouble(),
      );
    }).toList();
  }

  @override
  Future<List<ProfitTarget>> fetchAll() async {
    try {
      final json = await _api.get('profit-targets') as List<dynamic>;
      final targets = json
          .map((e) => ProfitTarget.fromJson(e as Map<String, dynamic>))
          .toList();
      _syncMemory(targets);
      await cache?.replaceAll(targets);
      return List.unmodifiable(targets);
    } on ApiException catch (e) {
      // Fallback ke cache SQLite jika koneksi internet terputus di lapangan.
      if (e.isNetworkError && cache != null) {
        final cached = await cache!.readAll();
        if (cached.isNotEmpty) {
          _syncMemory(cached);
          return List.unmodifiable(cached);
        }
      }
      rethrow;
    }
  }

  @override
  Future<ProfitTarget> save(String locationId, int amount) async {
    final parsedLocationId = int.tryParse(locationId);
    if (parsedLocationId == null ||
        parsedLocationId <= 0 ||
        amount < Validators.minProfitTargetAmount ||
        amount > 2000000000) {
      throw ArgumentError('Data target tidak valid');
    }

    var existing = _byLocation[locationId];
    if (existing == null && _byLocation.isEmpty) {
      // Muat daftar target dulu jika save() dipanggil sebelum fetchAll().
      await fetchAll();
      existing = _byLocation[locationId];
    }

    final Map<String, dynamic> json;
    if (existing != null) {
      json =
          await _api.put('profit-targets/${existing.id}', body: {'amount': amount})
              as Map<String, dynamic>;
    } else {
      try {
        json =
            await _api.post(
                  'profit-targets',
                  body: {'locationId': parsedLocationId, 'amount': amount},
                )
                as Map<String, dynamic>;
      } on ApiException catch (e) {
        // Jika lokasi ternyata sudah punya target di server (409), sinkronkan lalu PUT.
        if (e.statusCode == 409) {
          await fetchAll();
          final current = _byLocation[locationId];
          if (current != null) {
            return save(locationId, amount);
          }
        }
        rethrow;
      }
    }

    final saved = ProfitTarget.fromJson(json);
    _byLocation[saved.locationId] = saved;
    await cache?.upsert(saved);
    return saved;
  }

  @override
  Future<void> delete(int id) async {
    await _api.delete('profit-targets/$id');
    _byLocation.removeWhere((_, target) => target.id == id);
    await cache?.deleteById(id);
  }

  void _syncMemory(List<ProfitTarget> targets) {
    _byLocation
      ..clear()
      ..addEntries(targets.map((t) => MapEntry(t.locationId, t)));
  }
}
