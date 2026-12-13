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

  factory Location.fromMap(Map<String, dynamic> map) => Location(
    id: map['id'].toString(),
    name: map['name'] as String,
    note: map['note'] as String?,
    latitude: (map['latitude'] as num?)?.toDouble(),
    longitude: (map['longitude'] as num?)?.toDouble(),
  );

  bool get hasCoordinate => latitude != null && longitude != null;
}
