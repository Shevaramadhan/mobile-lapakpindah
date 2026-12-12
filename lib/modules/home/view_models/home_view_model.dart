// foundation.dart (bukan material.dart): ViewModel hanya butuh ChangeNotifier,
// tidak bergantung pada widget UI.
import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/utils/view_status.dart'; // murni Dart, bukan file UI
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';

/// ViewModel Beranda (M3: MVVM).
///
/// View (HomeScreen) → ViewModel (kelas ini) → Model/Data (HomeRepository).
/// ViewModel menyimpan state tampilan dan memberi tahu View lewat
/// `notifyListeners()` setiap kali state berubah.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({HomeRepository? repository})
    : _repository = repository ?? HomeRepository();

  // ── Sumber data (Dependency Injection lewat constructor) ──
  // Diisi dari main.dart agar Beranda membaca sesi yang sama dengan modul lain.
  final HomeRepository _repository;

  // ── State ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  DashboardSummary _summary = DashboardSummary.closed;

  // ── Getter untuk UI (UI hanya membaca, tidak mengubah langsung) ──
  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  DashboardSummary get summary => _summary;

  /// Sesi yang sedang berjalan (milik Modul 1), untuk lembar Tutup Lapak.
  SalesSession? get activeSession => _repository.activeSession;

  // ── Memuat data dashboard ──

  /// Memuat ringkasan dashboard. [simulateError] untuk menguji error state.
  Future<void> loadDashboard({bool simulateError = false}) async {
    // 1. Masuk loading state
    _status = ViewStatus.loading;
    notifyListeners();

    try {
      // 2. Ambil ringkasan dari repository
      _summary = await _repository.fetchSummary(simulateError: simulateError);
      _status = ViewStatus.success;
    } catch (e) {
      // 3. Gagal: simpan pesan error untuk ditampilkan ErrorView
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _status = ViewStatus.error;
    }
    notifyListeners();
  }
}
