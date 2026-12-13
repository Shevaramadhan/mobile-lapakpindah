import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/fcm_registration_card.dart';
import 'package:lapakpindah/core/widgets/notification_bell_button.dart';
import 'package:lapakpindah/core/widgets/skeleton_widgets.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/home/views/widgets/greeting_header.dart';
import 'package:lapakpindah/modules/home/views/widgets/module_grid.dart';
import 'package:lapakpindah/modules/home/views/widgets/net_estimate_card.dart';
import 'package:lapakpindah/modules/home/views/widgets/session_card.dart';
import 'package:lapakpindah/modules/home/views/widgets/trip_card.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_times_sheet.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/trip_route_panel.dart';
import 'package:lapakpindah/routes/app_routes.dart';

/// Screen Beranda LapakPindah (View pada MVVM).
///
/// File ini hanya mengatur state layar, aksi pengguna, dan susunan bagian.
/// Tampilan tiap bagian ada di folder `widgets/`.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onNavigateToTab, this.isActive = true});

  /// Callback pindah tab di bottom navigation (dipakai kartu modul).
  /// Index: 1 Lokasi, 2 Biaya, 3 Penjualan, 4 Evaluasi.
  final void Function(int index)? onNavigateToTab;

  /// true saat tab Beranda tampil. Sesi & total bisa berubah di tab lain,
  /// jadi ringkasan dimuat ulang setiap tab ini dibuka lagi.
  final bool isActive;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// true = data Beranda sengaja dibuat gagal (untuk menguji ErrorView).
  bool _simulateError = false;

  @override
  void initState() {
    super.initState();
    // Muat data setelah frame pertama agar aman memakai context.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboard());
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dijadwalkan setelah frame: notifyListeners tidak boleh saat build.
    if (widget.isActive && !oldWidget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboard());
    }
  }

  Future<void> _loadDashboard() {
    return context.read<HomeViewModel>().loadDashboard(
      simulateError: _simulateError,
    );
  }

  // ── Aksi: menu profil ──
  void _onProfileMenuSelected(String value) {
    if (value == 'onboarding') {
      Navigator.pushNamed(context, AppRoutes.onboarding, arguments: true);
    } else if (value == 'fcm') {
      _showFcmDialog();
    } else if (value == 'error') {
      setState(() => _simulateError = !_simulateError);
      _loadDashboard();
    } else if (value == 'logout') {
      _logout();
    }
  }

  /// Menampilkan dialog Status Perangkat FCM & salin FID tanpa memenuhi Beranda.
  void _showFcmDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FcmRegistrationCard(initiallyExpanded: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Tutup'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Dialog konfirmasi (dipakai oleh Keluar) ──

  /// Menampilkan dialog Ya/Batal. Mengembalikan true jika pengguna
  /// menekan tombol [confirmLabel]. Dialog mengembalikan nilai lewat
  /// Navigator.pop(context, hasil) (M4: Returning Data).
  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    // null = dialog ditutup tanpa memilih (misal ketuk di luar dialog)
    return result ?? false;
  }

  // ── Aksi: keluar akun ──
  Future<void> _logout() async {
    final confirmed = await _confirm(
      title: 'Keluar',
      message: 'Yakin ingin keluar dari akun ini?',
      confirmLabel: 'Keluar',
    );
    if (!confirmed || !mounted) return;

    await context.read<AuthViewModel>().logout();
    if (!mounted) return;

    // Kembali ke Login dan hapus semua layar sebelumnya dari stack
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  // ── Aksi: tutup lapak ──
  // Memakai lembar Tutup Lapak milik Modul 1 (FR-03): jam tutup tercatat
  // otomatis dan bisa dikoreksi sebelum sesi ditutup.
  Future<void> _closeSession(String locationName) async {
    final session = context.read<HomeViewModel>().activeSession;
    if (session == null) return;
    final closed = await showCloseSessionSheet(
      context,
      session: session,
      locationName: locationName,
    );
    if (closed == null || !mounted) return;

    await _loadDashboard();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lapak ditutup. Sesi jualan selesai.')),
    );
  }

  // ── Aksi: kartu perjalanan → Detail Lokasi tujuan (FR-04) ──
  // Lapak dibuka dari Detail Lokasi; setelah kembali, Beranda dimuat ulang
  // agar kartu lapak aktif langsung tampil.
  Future<void> _openTripLocation(Location location) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.locationDetail,
      arguments: location,
    );
    if (!mounted) return;
    await _loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    // Warna latar layar dari tema (scaffoldBackgroundColor)
    return Scaffold(
      appBar: _buildAppBar(),
      body: Consumer<HomeViewModel>(
        builder: (context, vm, _) {
          // Pilih tampilan sesuai status: loading (wireframe) / error / success
          return switch (vm.status) {
            ViewStatus.loading => const HomeSkeletonView(),
            ViewStatus.error => ErrorView(
              message: vm.errorMessage,
              onRetry: _loadDashboard,
            ),
            ViewStatus.success => _buildContent(vm.summary),
          };
        },
      ),
    );
  }

  // ── AppBar: logo + nama aplikasi + tombol profil ──
  // Warna, tinggi, gaya judul, dan garis bawah dari appBarTheme.
  PreferredSizeWidget _buildAppBar() {
    final colorScheme = Theme.of(context).colorScheme;

    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: AppSpacing.lg,
      title: Row(
        children: [
          Icon(
            Icons.storefront,
            color: colorScheme.onPrimaryContainer,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Text('LapakPindah'),
        ],
      ),
      actions: [
        const NotificationBellButton(size: 40),
        const SizedBox(width: AppSpacing.xs),
        PopupMenuButton<String>(
          tooltip: 'Profil',
          onSelected: _onProfileMenuSelected,
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'onboarding',
              child: Text('Lihat Panduan Aplikasi'),
            ),
            const PopupMenuItem(
              value: 'fcm',
              child: Text('Status Perangkat FCM'),
            ),
            if (kDebugMode)
              CheckedPopupMenuItem(
                value: 'error',
                checked: _simulateError,
                child: const Text('Simulasikan error'),
              ),
            const PopupMenuItem(value: 'logout', child: Text('Keluar')),
          ],
          // Avatar bulat bergaris seperti desain
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.lg),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainer,
                shape: BoxShape.circle,
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Icon(
                Icons.person_outline,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Isi Beranda (status success): susunan bagian dari folder widgets/ ──
  Widget _buildContent(DashboardSummary summary) {
    // Nama pengguna dari sesi login global (AuthViewModel)
    final userName = context.watch<AuthViewModel>().userName ?? 'Pengguna';
    // Perjalanan ke lokasi (Modul 1, FR-04); null jika tidak didaftarkan
    final trip = watchTrip(context);
    final tripTarget = trip != null && trip.isActive ? trip.target : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Tinggi peta menyesuaikan sisa ruang layar: tidak menyisakan ruang kosong di HP tinggi,
        // namun tetap muat 1 layar penuh di HP standar (390x844) tanpa scroll berlebih.
        final mapHeight = (constraints.maxHeight - 590).clamp(124.0, 220.0);
        // Saat perjalanan ke lokasi (FR-04) kartu estimasi bersih tidak tampil,
        // jadi peta kartu perjalanan boleh lebih tinggi (tetap muat 1 layar).
        final tripMapHeight = (constraints.maxHeight - 470).clamp(124.0, 400.0);

        return RefreshIndicator(
          // Tarik ke bawah untuk memuat ulang
          onRefresh: _loadDashboard,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 10,
                ),
                children: [
                  GreetingHeader(
                    userName: userName,
                    isSessionActive: summary.isSessionActive,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Kartu atas: lapak aktif → perjalanan ke lokasi → belum ada sesi
                  if (summary.isSessionActive)
                    ActiveSessionCard(
                      summary: summary,
                      mapHeight: mapHeight,
                      onClose: () =>
                          _closeSession(summary.locationName ?? 'lokasi ini'),
                    )
                  else if (tripTarget != null)
                    TripCard(
                      trip: trip!,
                      mapHeight: tripMapHeight,
                      onOpenLocation: () => _openTripLocation(tripTarget),
                    )
                  else
                    ClosedSessionCard(
                      onOpen: () => widget.onNavigateToTab?.call(1),
                    ),
                  // Estimasi bersih hanya relevan saat ada sesi aktif
                  if (summary.isSessionActive) ...[
                    const SizedBox(height: AppSpacing.sm),
                    NetEstimateCard(summary: summary),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  ModuleGrid(onNavigateToTab: widget.onNavigateToTab),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
