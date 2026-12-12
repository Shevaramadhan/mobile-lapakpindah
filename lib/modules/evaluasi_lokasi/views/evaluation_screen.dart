import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/view_status.dart';
import '../../../core/widgets/notification_bell_button.dart';
import '../../../core/widgets/skeleton_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../routes/app_routes.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../models/profit_target.dart';
import '../view_models/evaluation_view_model.dart';
import 'widgets/evaluation_card.dart';
import 'widgets/evaluation_tools_cards.dart';
import 'widgets/evaluation_widgets.dart';
import 'widgets/ranking_card_content.dart';
import 'widgets/target_progress_card.dart';
import 'widgets/trend_card_content.dart';

/// Layar Evaluasi Lokasi (FR-16 s.d. FR-20 — View pada MVVM).
///
/// Layar ini hanya mengatur siklus hidup, aksi pengguna, dan susunan kartu.
/// Tampilan setiap kartu dipisahkan ke folder `views/widgets/` sesuai prinsip Clean Code.
class EvaluationScreen extends StatefulWidget {
  const EvaluationScreen({super.key, this.isActive = true});
  final bool isActive;

  @override
  State<EvaluationScreen> createState() => _EvaluationScreenState();
}

class _EvaluationScreenState extends State<EvaluationScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.isActive) _scheduleLoad();
  }

  @override
  void didUpdateWidget(covariant EvaluationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _scheduleLoad();
  }

  void _scheduleLoad() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && widget.isActive) context.read<EvaluationViewModel>().load();
  });

  /// Navigasi ke form target dan muat ulang data setelah form ditutup.
  Future<void> _openTarget([String? locationId]) async {
    final result = await Navigator.pushNamed<ProfitTarget>(
      context,
      AppRoutes.targetForm,
      arguments: locationId,
    );
    if (!mounted) return;
    final vm = context.read<EvaluationViewModel>();
    if (result != null) vm.selectLocation(result.locationId);
    await vm.load();
  }

  /// Event hapus target: konfirmasi pengguna, hapus lewat ViewModel, tampilkan SnackBar.
  Future<void> _deleteTarget(ProfitTarget target, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus target laba?'),
        content: Text(
          'Target $name akan dihapus. Data evaluasi tidak berubah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final success = await context.read<EvaluationViewModel>().deleteTarget(
      target,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Target berhasil dihapus'
              : 'Target gagal dihapus. Coba lagi.',
        ),
      ),
    );
  }

  /// Event FR-19: ekspor laporan evaluasi ke PDF dan tawarkan aksi Bagikan.
  Future<void> _exportPdf(EvaluationViewModel vm, String ownerName) async {
    final file = await vm.exportPdf(ownerName: ownerName);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (file == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Gagal mengekspor laporan PDF. Coba lagi.'),
        ),
      );
      return;
    }
    final fileName = p.basename(file.path);
    messenger.showSnackBar(
      SnackBar(
        content: Text('Laporan PDF tersimpan: $fileName'),
        action: SnackBarAction(
          label: 'Bagikan',
          onPressed: () => vm.sharePdf(file),
        ),
      ),
    );
  }

  /// Event FR-20: aktifkan / matikan notifikasi pengingat mingguan.
  Future<void> _toggleReminder(EvaluationViewModel vm, bool enabled) async {
    final ok = await vm.toggleWeeklyReminder(enabled);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          !ok
              ? 'Gagal mengatur pengingat mingguan.'
              : enabled
              ? 'Pengingat mingguan aktif: setiap Minggu pukul 21:00 WIB'
              : 'Pengingat evaluasi mingguan dinonaktifkan',
        ),
      ),
    );
  }

  /// Event FR-20: kirim pratinjau notifikasi mingguan untuk uji langsung.
  Future<void> _testReminder(EvaluationViewModel vm) async {
    final ok = await vm.sendWeeklyReminderPreview();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Notifikasi pengingat evaluasi dikirim.'
              : 'Gagal mengirim notifikasi uji.',
        ),
      ),
    );
  }

  /// Aksi keluar dari menu profil di AppBar (seragam dengan HomeScreen).
  Future<void> _logout() async {
    AuthViewModel? auth;
    try {
      auth = context.read<AuthViewModel>();
    } on ProviderNotFoundException {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await auth.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  String _greetingName(BuildContext context) {
    try {
      final name = context.watch<AuthViewModel>().user?.displayName.trim();
      if (name != null && name.isNotEmpty) return name;
    } on ProviderNotFoundException {
      // Memungkinkan widget test terisolasi berjalan tanpa AuthViewModel.
    }
    return 'Pemilik Lapak';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();
    final vm = context.watch<EvaluationViewModel>();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final displayName = _greetingName(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: AppSpacing.lg,
        title: Row(
          children: [
            const EvaluationAsset('dashboard_brand'),
            const SizedBox(width: 7),
            Text('LapakPindah', style: textTheme.titleMedium),
          ],
        ),
        actions: [
          const NotificationBellButton(size: 36),
          const SizedBox(width: AppSpacing.xs),
          PopupMenuButton<String>(
            tooltip: 'Profil',
            onSelected: (value) {
              if (value == 'logout') _logout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('Keluar')),
            ],
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.lg),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: const Center(
                  child: EvaluationAsset('dashboard_profile_figma'),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: switch (vm.status) {
              ViewStatus.loading => const EvaluationSkeletonView(),
              ViewStatus.error => ErrorView(
                message: vm.errorMessage,
                onRetry: vm.load,
              ),
              ViewStatus.success => RefreshIndicator(
                onRefresh: vm.load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Halo, $displayName',
                            style: textTheme.bodySmall,
                          ),
                          Text('Evaluasi Lokasi', style: textTheme.titleLarge),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    EvaluationCard(child: RankingCardContent(vm: vm)),
                    const SizedBox(height: 10),
                    EvaluationCard(child: TrendCardContent(vm: vm)),
                    const SizedBox(height: 10),
                    TargetProgressCard(
                      vm: vm,
                      onEditTarget: _openTarget,
                      onDeleteTarget: _deleteTarget,
                    ),
                    const SizedBox(height: 10),
                    ManageTargetCard(
                      onTap: () => _openTarget(vm.selectedLocationId),
                    ),
                    const SizedBox(height: 10),
                    ExportPdfCard(
                      periodLabel: vm.periodLabel,
                      isExporting: vm.exportingPdf,
                      onExport: () => _exportPdf(vm, displayName),
                    ),
                    const SizedBox(height: 10),
                    WeeklyReminderCard(
                      enabled: vm.weeklyReminderEnabled,
                      isUpdating: vm.updatingReminder,
                      onToggle: (val) => _toggleReminder(vm, val),
                      onTestPreview: () => _testReminder(vm),
                    ),
                  ],
                ),
              ),
            },
          ),
        ),
      ),
    );
  }
}
