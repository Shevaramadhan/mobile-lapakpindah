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

  /// true jika koordinat lokasi sudah ditandai.
  bool get hasCoordinate => latitude != null && longitude != null;
}
