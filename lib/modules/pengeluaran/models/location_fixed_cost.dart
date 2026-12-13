class LocationOption {
  final String id;
  final String name;

  const LocationOption({required this.id, required this.name});
}

class LocationFixedCost {
  final String id;
  final String locationId;
  final String locationName;
  final String description;
  final double amount;

  const LocationFixedCost({
    required this.id,
    required this.locationId,
    required this.locationName,
    required this.description,
    required this.amount,
  });

  factory LocationFixedCost.fromMap(Map<String, dynamic> map) {
    return LocationFixedCost(
      id: map['id'] as String,
      locationId: map['location_id'] as String,
      locationName: (map['location_name'] as String?) ?? '',
      description: map['description'] as String,
      amount: (map['amount'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'location_id': locationId,
      'location_name': locationName,
      'description': description,
      'amount': amount,
    };
  }
}
