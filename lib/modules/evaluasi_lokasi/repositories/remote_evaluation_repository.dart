import '../../../core/network/api_client.dart';
import '../../sesi_lokasi/models/location.dart';
import '../models/evaluation_models.dart';
import '../models/profit_series.dart';
import 'evaluation_repository.dart';

/// Implementasi [EvaluationRepository] yang mengambil data evaluasi dari server Express.
///
/// Endpoint sesuai `docs/api/kontrak-api.md` bagian Modul 4:
/// - `GET /locations`
/// - `GET /evaluation/ranking?from=&to=`
/// - `GET /evaluation/trend?locationId=&period=daily|weekly`
/// - `GET /evaluation/report?from=&to=`
class RemoteEvaluationRepository extends EvaluationRepository {
  RemoteEvaluationRepository(this._api);

  final ApiClient _api;

  @override
  bool get isRemote => true;

  @override
  Future<List<Location>> fetchLocations() async {
    final json = await _api.get('locations') as List<dynamic>;
    return json.map((item) {
      final map = item as Map<String, dynamic>;
      return Location(
        id: map['id'].toString(),
        name: map['name'] as String,
        note: map['note'] as String?,
        latitude: (map['latitude'] as num?)?.toDouble(),
        longitude: (map['longitude'] as num?)?.toDouble(),
      );
    }).toList();
  }

  @override
  Future<List<LocationRanking>> fetchRanking({
    required List<Location> locations,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = _dateRangeQuery(from: from, to: to);
    final json =
        await _api.get(
              'evaluation/ranking',
              query: query.isEmpty ? null : query,
            )
            as List<dynamic>;
    return json
        .map((e) => LocationRanking.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<ProfitPoint>> fetchTrend({
    required String locationId,
    required TrendGrouping grouping,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = <String, String>{
      'locationId': locationId,
      'period': grouping == TrendGrouping.weekly ? 'weekly' : 'daily',
      ..._dateRangeQuery(from: from, to: to),
    };
    final json =
        await _api.get('evaluation/trend', query: query) as List<dynamic>;
    return json
        .map((e) => ProfitPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<EvaluationReport> fetchReport({
    required List<Location> locations,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = _dateRangeQuery(from: from, to: to);
    final json =
        await _api.get(
              'evaluation/report',
              query: query.isEmpty ? null : query,
            )
            as Map<String, dynamic>;
    return EvaluationReport.fromJson(json);
  }

  Map<String, String> _dateRangeQuery({DateTime? from, DateTime? to}) {
    final query = <String, String>{};
    if (from != null) query['from'] = EvaluationRepository.formatApiDate(from);
    if (to != null) {
      // Parameter `to` dari ViewModel lokal bersifat eksklusif (`today + 1`),
      // sedangkan kontrak API memakai tanggal akhir inklusif `YYYY-MM-DD`.
      final inclusiveTo = to.subtract(const Duration(days: 1));
      query['to'] = EvaluationRepository.formatApiDate(inclusiveTo);
    }
    return query;
  }
}
