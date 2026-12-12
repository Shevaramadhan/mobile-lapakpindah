/// Lokasi jualan (FR-01).
///
/// [latitude] & [longitude] diisi dari GPS perangkat (FR-02); null jika
/// koordinat belum ditandai.
class Location {
  final String id;
  final String name;
  final String? note;
  final double? latitude;
  final double? longitude;

  const Location({
    required this.id,
    required this.name,
    this.note,
    this.latitude,
    this.longitude,
  });

  /// Dari JSON server (`GET /locations`) atau baris SQLite: nama kolomnya
  /// sama (`id`, `name`, `note`, `latitude`, `longitude`). Id server berupa
  /// angka, di aplikasi disimpan sebagai teks.
  factory Location.fromMap(Map<String, dynamic> map) => Location(
    id: map['id'].toString(),
    name: map['name'] as String,
    note: map['note'] as String?,
    latitude: (map['latitude'] as num?)?.toDouble(),
    longitude: (map['longitude'] as num?)?.toDouble(),
  );

  /// true jika koordinat lokasi sudah ditandai.
  bool get hasCoordinate => latitude != null && longitude != null;
}
