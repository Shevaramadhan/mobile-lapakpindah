class ProfitTarget {
  const ProfitTarget({
    required this.id,
    required this.locationId,
    required this.amount,
    this.locationName,
    this.lastSessionProfit,
    this.achieved,
  });

  final int id;
  final String locationId;
  final int amount;
  final String? locationName;
  final int? lastSessionProfit;
  final bool? achieved;

  factory ProfitTarget.fromJson(Map<String, dynamic> json) => ProfitTarget(
    id: (json['id'] as num).toInt(),
    locationId: json['locationId'].toString(),
    amount: (json['amount'] as num).toInt(),
    locationName: json['locationName'] as String?,
    lastSessionProfit: (json['lastSessionProfit'] as num?)?.toInt(),
    achieved: json['achieved'] as bool?,
  );

  factory ProfitTarget.fromMap(Map<String, dynamic> map) => ProfitTarget(
    id: (map['id'] as num).toInt(),
    locationId: map['location_id'].toString(),
    amount: (map['amount'] as num).toInt(),
    locationName: map['location_name'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'location_id': int.parse(locationId),
    'amount': amount,
  };
}

class SavedTarget {
  const SavedTarget({required this.target, required this.locationName});
  final ProfitTarget target;
  final String locationName;
}

enum TargetResultAction { dashboard, another }
