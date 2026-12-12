import '../../sesi_lokasi/models/location.dart';

/// Memetakan satu objek JSON lokasi dari endpoint `GET /locations` menjadi [Location].
///
/// Ditempatkan di lapis model agar `RemoteEvaluationRepository` dan
/// `RemoteProfitTargetRepository` tidak menduplikasi kode parsing maupun saling mengimpor.
Location locationFromApiJson(Map<String, dynamic> map) => Location(
  id: map['id'].toString(),
  name: map['name'] as String,
  note: map['note'] as String?,
  latitude: (map['latitude'] as num?)?.toDouble(),
  longitude: (map['longitude'] as num?)?.toDouble(),
);

/// Peringkat satu lokasi pada periode evaluasi (FR-16).
class LocationRanking {
  const LocationRanking({
    required this.locationId,
    required this.locationName,
    required this.sessionCount,
    required this.totalSales,
    required this.totalExpense,
    required this.profit,
    required this.averageProfitPerSession,
  });

  final String locationId;
  final String locationName;
  final int sessionCount;
  final int totalSales;
  final int totalExpense;
  final int profit;
  final double averageProfitPerSession;

  bool get hasSessions => sessionCount > 0;

  factory LocationRanking.fromJson(Map<String, dynamic> json) =>
      LocationRanking(
        locationId: json['locationId'].toString(),
        locationName: json['locationName'] as String,
        sessionCount: (json['sessionCount'] as num).toInt(),
        totalSales: (json['totalSales'] as num).toInt(),
        totalExpense: (json['totalExpense'] as num).toInt(),
        profit: (json['profit'] as num).toInt(),
        averageProfitPerSession: (json['averageProfitPerSession'] as num)
            .toDouble(),
      );
}

/// Ringkasan laporan evaluasi lokasi untuk ekspor PDF (FR-19).
class EvaluationReport {
  const EvaluationReport({
    required this.from,
    required this.to,
    required this.ranking,
    required this.totalSales,
    required this.totalExpense,
    required this.totalProfit,
  });

  final String? from;
  final String? to;
  final List<LocationRanking> ranking;
  final int totalSales;
  final int totalExpense;
  final int totalProfit;

  factory EvaluationReport.fromJson(Map<String, dynamic> json) =>
      EvaluationReport(
        from: json['from'] as String?,
        to: json['to'] as String?,
        ranking: (json['ranking'] as List<dynamic>)
            .map((e) => LocationRanking.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalSales: (json['totalSales'] as num).toInt(),
        totalExpense: (json['totalExpense'] as num).toInt(),
        totalProfit: (json['totalProfit'] as num).toInt(),
      );
}
