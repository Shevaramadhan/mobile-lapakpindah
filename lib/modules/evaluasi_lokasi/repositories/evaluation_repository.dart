import '../../../core/network/api_client.dart';
import '../../sesi_lokasi/models/location.dart';
import '../models/evaluation_models.dart';
import '../models/profit_series.dart';
import 'remote_evaluation_repository.dart';

class EvaluationRepository {
  EvaluationRepository({
    List<SessionProfit> initialSessions = const [],
    bool demo = false,
    DateTime Function()? now,
  }) : _sessions = [
         ...initialSessions,
         if (demo) ..._demoSessions((now ?? DateTime.now)()),
       ];

  factory EvaluationRepository.auto({bool demo = false, ApiClient? api}) {
    final client = api ?? ApiClient.shared;
    if (client != null) return RemoteEvaluationRepository(client);
    return EvaluationRepository(demo: demo);
  }

  final List<SessionProfit> _sessions;

  bool get isRemote => false;

  Future<List<Location>?> fetchLocations() async => null;

  Future<List<SessionProfit>> fetchSessions() async =>
      List.unmodifiable(_sessions);

  Future<List<LocationRanking>> fetchRanking({
    required List<Location> locations,
    DateTime? from,
    DateTime? to,
  }) async {
    final sessions = await fetchSessions();
    final items = <LocationRanking>[];
    for (final location in locations) {
      final filtered = sessions.where((s) {
        if (s.locationId != location.id) return false;
        if (from != null && s.date.isBefore(from)) return false;
        if (to != null && !s.date.isBefore(to)) return false;
        return true;
      }).toList();

      final totalSales = filtered.fold<int>(0, (sum, s) => sum + s.revenue);
      final totalExpense = filtered.fold<int>(0, (sum, s) => sum + s.expense);
      final profit = totalSales - totalExpense;
      final average = filtered.isEmpty ? 0.0 : profit / filtered.length;

      items.add(
        LocationRanking(
          locationId: location.id,
          locationName: location.name,
          sessionCount: filtered.length,
          totalSales: totalSales,
          totalExpense: totalExpense,
          profit: profit,
          averageProfitPerSession: average,
        ),
      );
    }

    items.sort((a, b) {
      if (a.hasSessions != b.hasSessions) return a.hasSessions ? -1 : 1;
      final byAvg = b.averageProfitPerSession.compareTo(
        a.averageProfitPerSession,
      );
      if (byAvg != 0) return byAvg;
      return a.locationName.compareTo(b.locationName);
    });
    return items;
  }

  Future<List<ProfitPoint>> fetchTrend({
    required String locationId,
    required TrendGrouping grouping,
    DateTime? from,
    DateTime? to,
  }) async {
    final sessions = await fetchSessions();
    final filtered = sessions.where((s) {
      if (s.locationId != locationId) return false;
      if (from != null && s.date.isBefore(from)) return false;
      if (to != null && !s.date.isBefore(to)) return false;
      return true;
    }).toList();
    return groupProfits(filtered, grouping);
  }

  Future<EvaluationReport> fetchReport({
    required List<Location> locations,
    DateTime? from,
    DateTime? to,
  }) async {
    final ranking = await fetchRanking(
      locations: locations,
      from: from,
      to: to,
    );
    final totalSales = ranking.fold<int>(0, (sum, i) => sum + i.totalSales);
    final totalExpense = ranking.fold<int>(0, (sum, i) => sum + i.totalExpense);
    return EvaluationReport(
      from: from == null ? null : formatApiDate(from),
      to: to == null ? null : formatApiDate(to),
      ranking: ranking,
      totalSales: totalSales,
      totalExpense: totalExpense,
      totalProfit: totalSales - totalExpense,
    );
  }

  static String formatApiDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static List<SessionProfit> _demoSessions(DateTime today) {
    const profits = [350000, 430000, 390000, 530000, 470000, 590000, 390000];
    return [
      for (var index = 0; index < profits.length; index++)
        SessionProfit(
          id: 'contoh-$index',
          locationId: 'demo-cfd',
          date: DateTime(today.year, today.month, today.day - 6 + index),
          revenue: profits[index] + 25000,
          expense: 25000,
        ),
      for (var index = 0; index < 7; index++)
        SessionProfit(
          id: 'kantor-$index',
          locationId: 'demo-office',
          date: DateTime(today.year, today.month, today.day - 6 + index),
          revenue: 405000,
          expense: 25000,
        ),
    ];
  }
}
