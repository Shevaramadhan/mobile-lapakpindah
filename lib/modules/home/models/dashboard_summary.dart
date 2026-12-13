class DashboardSummary {

  final bool isSessionActive;

  final String? locationName;

  final double? latitude;
  final double? longitude;

  final DateTime? openTime;
  final DateTime? plannedCloseTime;

  final double totalSales;
  final double totalExpense;

  const DashboardSummary({
    required this.isSessionActive,
    this.locationName,
    this.latitude,
    this.longitude,
    this.openTime,
    this.plannedCloseTime,
    this.totalSales = 0,
    this.totalExpense = 0,
  });

  static const closed = DashboardSummary(isSessionActive: false);

  bool get hasCoordinate => latitude != null && longitude != null;

  double get netProfit => totalSales - totalExpense;

  bool get isBreakEven => totalSales > totalExpense;
}
