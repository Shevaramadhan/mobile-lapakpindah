import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

/// Data layer Beranda (M3: lapisan Data pada MVVM).
///
/// Beranda tidak menyimpan data sendiri. Ringkasan disusun dari modul lain:
/// - sesi aktif & lokasi  → Modul 1 (`SessionRepository.auto`, `LocationRepository.auto`)
/// - total pengeluaran    → Modul 2 (`PengeluaranRepository.auto`)
/// - total penjualan      → Modul 3 (`GET /sales/break-even` saat mode VPS aktif,
///   fallback aman ke `0` selama endpoint Modul 3 belum tersedia atau mode lokal).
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

  /// Sesi yang sedang berjalan (dipakai tombol "Tutup lapak" di Beranda).
  SalesSession? get activeSession => _sessions.activeSession;

  // ── Read ──

  /// Mengambil ringkasan dashboard hari ini.
  /// [simulateError] = true sengaja melempar Exception untuk menguji error state.
  Future<DashboardSummary> fetchSummary({bool simulateError = false}) async {
    // Pada mode lokal, beri jeda singkat agar state loading tetap bisa diamati/diuji.
    if (_api == null) {
      await Future.delayed(const Duration(milliseconds: 600));
    }
    if (simulateError) {
      throw Exception('Gagal memuat ringkasan dashboard.');
    }

    // 1. Ambil sesi aktif (mode VPS: GET /sessions/active + cache SQLite).
    final session = await _sessions.fetchActive();
    if (session == null) return DashboardSummary.closed;

    // 2. Pastikan data lokasi (nama + koordinat peta) tersedia walau Beranda dibuka lebih dulu.
    var location = _locations.findById(session.locationId);
    if (location == null) {
      try {
        await _locations.fetchAll();
        location = _locations.findById(session.locationId);
      } catch (_) {
        // Tetap tampilkan sesi aktif meski daftar lokasi gagal dimuat.
      }
    }

    // 3. Ambil pengeluaran sesi aktif (mode VPS: GET /expenses?sessionId= + cache SQLite).
    double totalExpense = 0;
    try {
      final expenses = await _expenses.fetchExpensesBySession(session.id);
      totalExpense = expenses.fold<double>(0, (sum, e) => sum + e.amount);
    } catch (_) {
      totalExpense = 0;
    }

    // 4. Ambil total penjualan sesi aktif dari server (GET /sales/break-even — Modul 3).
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
      // Aman kembali ke 0 jika endpoint Modul 3 belum dideploy atau belum ada transaksi.
    }
    return 0;
  }
}
