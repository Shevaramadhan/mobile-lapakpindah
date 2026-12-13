import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_location_cache.dart';

/// [LocationRepository] versi server: REST API + cache SQLite (FR-01).
///
/// Endpoint sesuai `docs/api/kontrak-api.md` (repo backend), bagian Modul 1:
/// - `GET /locations`          → daftar lokasi
/// - `POST /locations`         → tambah
/// - `PUT /locations/:id`      → ubah (semua kolom dikirim)
/// - `DELETE /locations/:id`   → hapus; `409` jika lokasi sudah punya sesi
///
/// Semua [ApiException] diubah menjadi [LocationException], jadi
/// ViewModel tidak perlu tahu data datang dari server atau memori.
class RemoteLocationRepository extends LocationRepository {
  RemoteLocationRepository(this._api, {this.cache});

  final ApiClient _api;
  final SqliteLocationCache? cache;

  @override
  bool get isRemote => true;

  // ── Read ──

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
      // Internet putus di lapangan → pakai salinan terakhir di SQLite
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

  // ── Create ──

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

  // ── Update ──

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

  // ── Delete ──

  @override
  Future<void> delete(String id) async {
    try {
      await _api.delete('locations/$id');
    } on ApiException catch (e) {
      // Server menolak: lokasi masih punya riwayat sesi (NFR-05)
      if (e.statusCode == 409) throw const LocationInUseException();
      throw LocationException(e.message);
    }
    removeFromMemory(id);
    await cache?.deleteById(id);
  }

  // ── Bagian dalam ──

  /// Isi request tambah/ubah. Semua kolom selalu dikirim karena `PUT`
  /// mengganti seluruh isi lokasi: koordinat yang tidak dikirim akan hilang.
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

  /// Menjalankan request simpan; error server diubah ke pesan yang ramah.
  Future<dynamic> _send(Future<dynamic> Function() request) async {
    try {
      return await request();
    } on ApiException catch (e) {
      // 422: tampilkan pesan kolom pertama, misal "Nama lokasi wajib diisi"
      final message = e.fieldErrors.isNotEmpty
          ? e.fieldErrors.values.first
          : e.message;
      throw LocationException(message);
    }
  }

  /// Lokasi hasil simpan dari server → disimpan juga di memori & SQLite.
  Future<Location> _remember(dynamic json) async {
    final saved = Location.fromMap(json as Map<String, dynamic>);
    upsertInMemory(saved);
    await cache?.upsert(saved);
    return saved;
  }
}
