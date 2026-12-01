import '../../../core/network/api_client.dart';
import '../../sesi_lokasi/models/location.dart';
import '../models/evaluation_models.dart';
import '../models/profit_series.dart';
import 'remote_evaluation_repository.dart';

/// Sumber data evaluasi (peringkat, tren, dan laporan).
///
/// Secara default berjalan di memori (data contoh saat `LAPAK_DEMO=true`) agar
/// unit/widget test dan mode offline tetap berjalan tanpa server.
/// Gunakan [EvaluationRepository.auto] untuk otomatis memakai server ketika
/// aplikasi dijalankan dengan `--dart-define=API_BASE_URL=...`.
class EvaluationRepository {
  EvaluationRepository({
    List<SessionProfit> initialSessions = const [],
    bool demo = false,
    DateTime Function()? now,
  }) : _sessions = [
         ...initialSessions,
         if (demo) ..._demoSessions((now ?? DateTime.now)()),
       ];

  /// Memilih versi server jika `API_BASE_URL` terkonfigurasi, selain itu lokal.
  factory EvaluationRepository.auto({bool demo = false, ApiClient? api}) {
    final client = api ?? ApiClient.shared;
    if (client != null) return RemoteEvaluationRepository(client);
    return EvaluationRepository(demo: demo);
  }

  final List<SessionProfit> _sessions;

  /// true jika repository ini mengambil data dari backend REST API.
  bool get isRemote => false;

  /// Mengembalikan daftar lokasi dari server (null pada mode lokal agar
  /// ViewModel tetap memakai `LocationRepository` lokal).
  Future<List<Location>?> fetchLocations() async => null;

  /// Berikan daftar sesi tanpa membolehkan ViewModel mengubah sumber aslinya.
  Future<List<SessionProfit>> fetchSessions() async =>
      List.unmodifiable(_sessions);

  /// FR-16: Hitung peringkat lokasi dari sesi lokal.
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

  /// FR-17: Hitung titik tren laba lokasi dari sesi lokal.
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

  /// FR-19: Susun data ringkasan laporan untuk ekspor PDF.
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

  /// Format tanggal lokal/UTC menjadi `YYYY-MM-DD` sesuai kontrak API.
  static String formatApiDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Buat sesi contoh hanya untuk demonstrasi, bukan transaksi riil pengguna.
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
