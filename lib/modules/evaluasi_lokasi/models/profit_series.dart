enum TrendGrouping { daily, weekly }

enum EvaluationPeriod { week, month, all }

class SessionProfit {
  const SessionProfit({
    required this.id,
    required this.locationId,
    required this.date,
    required this.revenue,
    required this.expense,
  });
  final String id;
  final String locationId;
  final DateTime date;
  final int revenue;
  final int expense;

  int get profit => revenue - expense;
}

class ProfitPoint {
  const ProfitPoint(this.date, this.profit);
  final DateTime date;
  final int profit;

  factory ProfitPoint.fromJson(Map<String, dynamic> json) => ProfitPoint(
    DateTime.parse(json['periodStart'] as String),
    (json['profit'] as num).toInt(),
  );
}

List<ProfitPoint> groupProfits(
  List<SessionProfit> sessions,
  TrendGrouping grouping,
) {
  final totals = <DateTime, int>{};
  for (final session in sessions) {

    var date = DateTime(
      session.date.year,
      session.date.month,
      session.date.day,
    );
    if (grouping == TrendGrouping.weekly) {

      date = DateTime(date.year, date.month, date.day - date.weekday + 1);
    }

    totals[date] = (totals[date] ?? 0) + session.profit;
  }

  final dates = totals.keys.toList()..sort();
  return [for (final date in dates) ProfitPoint(date, totals[date]!)];
}
