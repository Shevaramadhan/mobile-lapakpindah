import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';

/// Error dari proses data lokasi (pesan siap ditampilkan ke pengguna).
class LocationException implements Exception {
  final String message;
  const LocationException(this.message);

  @override
  String toString() => message;
}

/// Data layer lokasi (M3: lapisan Data pada MVVM).
///
/// Penyimpanan sementara selama aplikasi berjalan.
class LocationRepository {
  LocationRepository({List<Location> initialLocations = const []})
    : _locations = List.of(initialLocations);
  // ── Penyimpanan di memori ──
  // Bukan `static`: list ikut hilang saat aplikasi ditutup.
  final List<Location> _locations;

  // ── Read ──
  Future<List<Location>> fetchAll() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.unmodifiable(_locations);
  }

  /// Lokasi dengan [id] tertentu, atau null. Dipakai modul lain untuk
  /// menampilkan nama lokasi sebuah sesi.
  Location? findById(String id) {
    for (final location in _locations) {
      if (location.id == id) return location;
    }
    return null;
  }

  /// true jika nama sudah dipakai lokasi lain (huruf besar/kecil dianggap sama).
  /// [exceptId]: lokasi yang sedang diubah, tidak dihitung sebagai "lain".
  bool isNameTaken(String name, {String? exceptId}) {
    final key = _normalize(name);
    return _locations.any(
      (location) => location.id != exceptId && _normalize(location.name) == key,
    );
  }

  // ── Create ──
  /// [latitude] & [longitude] opsional (FR-02), tetapi harus diisi berpasangan.
  Future<Location> add({
    required String name,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    _checkRules(name, latitude, longitude);

    final location = Location(
      // id unik sederhana dari waktu sekarang
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      note: _cleanNote(note),
      latitude: latitude,
      longitude: longitude,
    );
    _locations.add(location);
    return location;
  }

  // ── Update ──
  /// Mengganti nama, catatan, dan koordinat lokasi [id]. Id tetap sama,
  /// jadi sesi jualan yang sudah ada tetap menempel ke lokasi ini.
  Future<Location> update(
    String id, {
    required String name,
    String? note,
    double? latitude,
    double? longitude,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    final index = _indexOf(id);
    _checkRules(name, latitude, longitude, exceptId: id);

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

  // ── Delete ──
  /// Menghapus lokasi [id].
  ///
  /// Repository ini tidak mengenal sesi jualan (aturan MVVM: antar-repository
  /// tidak saling mengenal), jadi pemeriksaan "lokasi sudah punya sesi"
  /// dilakukan di ViewModel sebelum memanggil method ini (FR-01, NFR-05).
  Future<void> delete(String id) async {
    await Future.delayed(const Duration(milliseconds: 300));
    _locations.removeAt(_indexOf(id));
  }

  // ── Aturan data bersama (Create & Update) ──

  /// Pengaman kedua setelah validasi form: nama wajib & unik, koordinat
  /// harus berpasangan.
  void _checkRules(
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

  /// Catatan kosong disimpan sebagai null.
  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// " CFD Jam Gadang " → "cfd jam gadang" (untuk membandingkan nama:
  /// spasi di awal/akhir dibuang, huruf besar/kecil dianggap sama).
  static String _normalize(String name) => name.trim().toLowerCase();
}
