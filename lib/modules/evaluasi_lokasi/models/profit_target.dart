/// Satu target laba per sesi yang dimiliki sebuah lokasi.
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

  /// Konversi dari JSON kontrak API backend (`GET/POST/PUT /profit-targets`).
  factory ProfitTarget.fromJson(Map<String, dynamic> json) => ProfitTarget(
    id: (json['id'] as num).toInt(),
    locationId: json['locationId'].toString(),
    amount: (json['amount'] as num).toInt(),
    locationName: json['locationName'] as String?,
    lastSessionProfit: (json['lastSessionProfit'] as num?)?.toInt(),
    achieved: json['achieved'] as bool?,
  );

  /// Konversi dari baris SQLite (`DbTables.profitTargets`).
  factory ProfitTarget.fromMap(Map<String, dynamic> map) => ProfitTarget(
    id: (map['id'] as num).toInt(),
    locationId: map['location_id'].toString(),
    amount: (map['amount'] as num).toInt(),
    locationName: map['location_name'] as String?,
  );

  /// Konversi ke Map kolom SQLite (hanya jika `locationId` berupa integer valid).
  Map<String, dynamic> toMap() => {
    'id': id,
    'location_id': int.parse(locationId),
    'amount': amount,
  };
}

/// Data navigasi: hasil yang benar-benar dikembalikan repository setelah simpan.
class SavedTarget {
  const SavedTarget({required this.target, required this.locationName});
  final ProfitTarget target;
  final String locationName;
}

/// Pilihan pengguna saat menutup halaman hasil penyimpanan.
enum TargetResultAction { dashboard, another }
