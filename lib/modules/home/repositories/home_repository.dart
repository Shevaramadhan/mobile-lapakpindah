import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

/// Data layer Beranda (M3: lapisan Data pada MVVM).
///
/// Beranda tidak menyimpan data sendiri. Ringkasan disusun dari modul lain:
/// - sesi aktif & lokasi  → Modul 1 (SessionRepository, LocationRepository)
/// - total pengeluaran    → Modul 2 (PengeluaranRepository)
/// - total penjualan      → Modul 3 (SaleRepository), MENYUSUL: id sesi Modul 3
///   masih `int`, sedangkan id sesi Modul 1 `String`. Sementara ditampilkan 0.
class HomeRepository {
  HomeRepository({
    SessionRepository? sessionRepository,
    LocationRepository? locationRepository,
    PengeluaranRepository? expenseRepository,
  }) : _sessions = sessionRepository ?? SessionRepository(),
       _locations = locationRepository ?? LocationRepository(),
       _expenses = expenseRepository ?? PengeluaranRepository();

  final SessionRepository _sessions;
  final LocationRepository _locations;
  final PengeluaranRepository _expenses;

  /// Sesi yang sedang berjalan (dipakai tombol "Tutup lapak" di Beranda).
  SalesSession? get activeSession => _sessions.activeSession;

  // ── Read ──

  /// Mengambil ringkasan dashboard hari ini.
  /// [simulateError] = true sengaja melempar Exception untuk menguji error state.
  Future<DashboardSummary> fetchSummary({bool simulateError = false}) async {
    // Simulasi waktu proses agar loading state di UI bisa diuji.
    await Future.delayed(const Duration(milliseconds: 600));
    if (simulateError) {
      throw Exception('Gagal memuat ringkasan dashboard.');
    }

    // Lapak sedang tutup → tidak ada data sesi.
    final session = await _sessions.fetchActive();
    if (session == null) return DashboardSummary.closed;

    final location = _locations.findById(session.locationId);
    final expenses = await _expenses.fetchExpensesBySession(session.id);
    return DashboardSummary(
      isSessionActive: true,
      locationName: location?.name ?? 'Lokasi',
      latitude: location?.latitude,
      longitude: location?.longitude,
      openTime: session.openTime,
      plannedCloseTime: session.plannedCloseTime,
      // TODO(Modul 3): ganti dengan SaleRepository().getTotalBySession(session.id)
      // setelah Sale.sessionId memakai String.
      totalSales: 0,
      totalExpense: expenses.fold<double>(0, (sum, e) => sum + e.amount),
    );
  }
}
