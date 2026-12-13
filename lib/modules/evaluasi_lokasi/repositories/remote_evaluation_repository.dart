import '../../../core/network/api_client.dart';
import '../../sesi_lokasi/models/location.dart';
import '../models/evaluation_models.dart';
import '../models/profit_series.dart';
import 'evaluation_repository.dart';

class RemoteEvaluationRepository extends EvaluationRepository {
  RemoteEvaluationRepository(this._api);

  final ApiClient _api;

  @override
  bool get isRemote => true;

  @override
  Future<List<Location>> fetchLocations() async {
    final json = await _api.get('locations') as List<dynamic>;
    return json
        .map((item) => locationFromApiJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<LocationRanking>> fetchRanking({
    required List<Location> locations,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = _dateRangeQuery(from: from, to: to);
    final json = await _api.get(
      'evaluation/ranking',
      query: query.isEmpty ? null : query,
    ) as List<dynamic>;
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
    final json = await _api.get(
      'evaluation/report',
      query: query.isEmpty ? null : query,
    ) as Map<String, dynamic>;
    return EvaluationReport.fromJson(json);
  }

  Map<String, String> _dateRangeQuery({DateTime? from, DateTime? to}) {
    final query = <String, String>{};
    if (from != null) query['from'] = EvaluationRepository.formatApiDate(from);
    if (to != null) {

      final inclusiveTo = to.subtract(const Duration(days: 1));
      query['to'] = EvaluationRepository.formatApiDate(inclusiveTo);
    }
    return query;
  }
}
