import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

class HomeRepository {
  HomeRepository({
    SessionRepository? sessionRepository,
    LocationRepository? locationRepository,
    PengeluaranRepository? expenseRepository,
    ApiClient? apiClient,
  }) : _sessions = sessionRepository ?? SessionRepository.auto(),
       _locations = locationRepository ?? LocationRepository.auto(),
       _expenses = expenseRepository ?? PengeluaranRepository.auto(),
       _api = apiClient ?? ApiClient.shared;

  final SessionRepository _sessions;
  final LocationRepository _locations;
  final PengeluaranRepository _expenses;
  final ApiClient? _api;

  SalesSession? get activeSession => _sessions.activeSession;

  Future<DashboardSummary> fetchSummary({bool simulateError = false}) async {

    if (_api == null) {
      await Future.delayed(const Duration(milliseconds: 600));
    }
    if (simulateError) {
      throw Exception('Gagal memuat ringkasan dashboard.');
    }

    final session = await _sessions.fetchActive();
    if (session == null) return DashboardSummary.closed;

    var location = _locations.findById(session.locationId);
    if (location == null) {
      try {
        await _locations.fetchAll();
        location = _locations.findById(session.locationId);
      } catch (_) {

      }
    }

    double totalExpense = 0;
    try {
      final expenses = await _expenses.fetchExpensesBySession(session.id);
      totalExpense = expenses.fold<double>(0, (sum, e) => sum + e.amount);
    } catch (_) {
      totalExpense = 0;
    }

    final totalSales = await _fetchRemoteActiveSales();

    return DashboardSummary(
      isSessionActive: true,
      locationName: location?.name ?? 'Lokasi',
      latitude: location?.latitude,
      longitude: location?.longitude,
      openTime: session.openTime,
      plannedCloseTime: session.plannedCloseTime,
      totalSales: totalSales,
      totalExpense: totalExpense,
    );
  }

  Future<double> _fetchRemoteActiveSales() async {
    final api = _api;
    if (api == null) return 0;
    try {
      final json = await api.get('sales/break-even');
      if (json is Map && json['totalSales'] is num) {
        return (json['totalSales'] as num).toDouble();
      }
    } catch (_) {

    }
    return 0;
  }
}
