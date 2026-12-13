class SalesSession {
  final String id;
  final String locationId;
  final DateTime openTime;
  final DateTime plannedCloseTime;
  final DateTime? closeTime;

  const SalesSession({
    required this.id,
    required this.locationId,
    required this.openTime,
    required this.plannedCloseTime,
    this.closeTime,
  });

  factory SalesSession.fromJson(Map<String, dynamic> json) {
    final closedAt = json['closedAt'] as String?;
    return SalesSession(
      id: json['id'].toString(),
      locationId: json['locationId'].toString(),
      openTime: DateTime.parse(json['openedAt'] as String).toLocal(),
      plannedCloseTime: DateTime.parse(json['plannedCloseAt'] as String)
          .toLocal(),
      closeTime: closedAt == null ? null : DateTime.parse(closedAt).toLocal(),
    );
  }

  bool get isActive => closeTime == null;

  Duration duration(DateTime now) => (closeTime ?? now).difference(openTime);

  SalesSession copyWith({
    DateTime? openTime,
    DateTime? plannedCloseTime,
    DateTime? closeTime,
  }) {
    return SalesSession(
      id: id,
      locationId: locationId,
      openTime: openTime ?? this.openTime,
      plannedCloseTime: plannedCloseTime ?? this.plannedCloseTime,
      closeTime: closeTime ?? this.closeTime,
    );
  }
}
