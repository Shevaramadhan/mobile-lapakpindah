import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/custom_button.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/active_session_banner.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/open_session_sheet.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_tile.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_times_sheet.dart';
import 'package:lapakpindah/routes/app_routes.dart';

/// Layar Detail Lokasi (Figma M1·3 & M1·3b): info lokasi, sesi aktif di sini,
/// riwayat sesi di lokasi ini, dan tombol "Buka lapak di sini" / "Tutup lapak"
/// (FR-03). Riwayat semua lokasi ada di layar Riwayat Sesi (tab Lokasi).
///
/// Tombol "Rute" (FR-04) membuka petunjuk arah di Google Maps; nonaktif
/// jika lokasi belum punya koordinat.
/// Ikon pensil & tempat sampah di AppBar: ubah & hapus lokasi (FR-01).
class LocationDetailScreen extends StatelessWidget {
  const LocationDetailScreen({super.key, required this.location});

  /// Lokasi saat layar dibuka. Data terbaru (setelah diubah) dibaca dari
  /// LocationViewModel di build().
  final Location location;

  // ── Event: ikon pensil → form Ubah Lokasi (FR-01) ──
  Future<void> _edit(BuildContext context, Location current) async {
    final result = await Navigator.pushNamed(
      context,
      AppRoutes.locationForm,
      arguments: current,
    );
    if (result is! Location || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Perubahan lokasi disimpan')));
  }

  // ── Event: ikon tempat sampah → hapus lokasi (FR-01) ──
  Future<void> _delete(BuildContext context, Location current) async {
    final locationVm = context.read<LocationViewModel>();

    // 1. Lokasi yang sudah punya sesi tidak boleh dihapus (NFR-05):
    //    langsung beri penjelasan, tanpa dialog konfirmasi hapus.
    final hasHistory = await context.read<SessionViewModel>().hasSessionsAt(
      current.id,
    );
    if (!context.mounted) return;
    if (hasHistory) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Lokasi tidak dapat dihapus'),
          content: Text(LocationViewModel.cannotDeleteMessage(current)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
      return;
    }

    // 2. Konfirmasi dulu agar tidak terhapus karena salah ketuk
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus lokasi?'),
        content: Text(
          '"${current.name}" akan dihapus dari daftar lokasi. '
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    // 3. Hapus lewat ViewModel (aturan sesi dicek lagi di sana)
    final deleted = await locationVm.deleteLocation(
      current,
      hasSessionHistory: hasHistory,
    );
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (deleted) {
      // Kembali ke Daftar; SnackBar tetap tampil karena messenger milik app
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(content: Text('Lokasi "${current.name}" dihapus')),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(locationVm.deleteError ?? 'Gagal menghapus')),
      );
    }
  }

  // ── Event: tombol "Rute" → petunjuk arah di Google Maps (FR-04) ──
  Future<void> _openRoute(BuildContext context, Location current) async {
    final opened = await context.read<LocationViewModel>().openDirections(
      current,
    );
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Google Maps tidak dapat dibuka. Pastikan Google Maps atau browser '
          'terpasang di HP.',
        ),
      ),
    );
  }

  // ── Event: tombol bawah saat belum ada sesi → lembar Buka Lapak ──
  Future<void> _openSession(BuildContext context, Location current) async {
    final session = await showOpenSessionSheet(context, current);
    if (session == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Lapak di ${current.name} dibuka')));
  }

  // ── Event: tombol bawah saat sesi aktif di sini → lembar Tutup Lapak ──
  Future<void> _closeSession(
    BuildContext context,
    Location current,
    SalesSession active,
  ) async {
    final session = await showCloseSessionSheet(
      context,
      session: active,
      locationName: current.name,
    );
    if (session == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lapak ditutup. Sesi jualan selesai.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // Data terbaru: setelah diubah lewat form, layar ini ikut berubah
    final current =
        context.watch<LocationViewModel>().findById(location.id) ?? location;

    return Consumer<SessionViewModel>(
      builder: (context, vm, _) {
        final active = vm.activeSession;
        final isOpenHere = vm.isOpenAt(location.id);
        // Semua sesi selesai di lokasi ini, terbaru di atas
        final history = vm
            .sessionsAt(location.id)
            .where((s) => !s.isActive)
            .toList();

        return Scaffold(
          // Layar tanpa isian ketik: tidak perlu menyusut saat keyboard muncul
          // (misal saat mengetik jam di lembar Buka/Tutup Lapak), sehingga peta
          // tidak ikut digambar ulang di setiap frame animasi keyboard.
          resizeToAvoidBottomInset: false,
          appBar: AppBar(
            title: const Text('Detail Lokasi'),
            actions: [
              IconButton(
                tooltip: 'Ubah lokasi',
                onPressed: () => _edit(context, current),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Hapus lokasi',
                onPressed: () => _delete(context, current),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _InfoCard(
                location: current,
                // null = tombol nonaktif (koordinat belum ditandai)
                onRoute: current.hasCoordinate
                    ? () => _openRoute(context, current)
                    : null,
              ),
              const SizedBox(height: AppSpacing.lg),

              if (isOpenHere) ...[
                _ActiveHereCard(session: active!),
                const SizedBox(height: AppSpacing.lg),
              ],

              // ── Riwayat sesi di lokasi ini saja ──
              Text(
                history.isEmpty
                    ? 'Riwayat sesi di sini'
                    : 'Riwayat sesi di sini (${history.length})',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (history.isEmpty)
                Text(
                  'Belum ada sesi selesai di sini.',
                  style: textTheme.bodySmall,
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < history.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          title: Text(
                            formatDay(history[i].openTime),
                            style: textTheme.bodyMedium,
                          ),
                          trailing: Text(
                            sessionTimeRange(history[i]),
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),

          // ── Bar bawah: tombol sesuai keadaan sesi ──
          bottomNavigationBar: _BottomBar(
            child: isOpenHere
                ? LapakPrimaryButton(
                    label: 'Tutup lapak',
                    onPressed: () => _closeSession(context, current, active!),
                  )
                : active != null
                // Aturan PRD: hanya satu sesi aktif → tombol nonaktif
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Tutup lapak di '
                        '${_nameOf(context, active.locationId)} dulu.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const LapakPrimaryButton(
                        label: 'Buka lapak di sini',
                        onPressed: null,
                      ),
                    ],
                  )
                : LapakPrimaryButton(
                    label: 'Buka lapak di sini',
                    onPressed: () => _openSession(context, current),
                  ),
          ),
        );
      },
    );
  }

  String _nameOf(BuildContext context, String locationId) =>
      context.read<LocationViewModel>().nameOf(locationId);
}

/// Kartu info lokasi: peta (jika ada koordinat), nama, catatan, koordinat.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.location, required this.onRoute});
  final Location location;
  final VoidCallback? onRoute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180, // peta sedikit lebih tinggi
            child: location.hasCoordinate
                ? LocationMap(
                    // Key ikut koordinat: setelah diubah, peta pindah ke titik baru
                    key: ValueKey('${location.latitude},${location.longitude}'),
                    latitude: location.latitude!,
                    longitude: location.longitude!,
                  )
                : Container(
                    color: colorScheme.surfaceContainer,
                    child: Icon(
                      Icons.map_outlined,
                      size: 32,
                      color: colorScheme.outline,
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(location.name, style: textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  location.note ?? 'Tanpa catatan',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      location.hasCoordinate
                          ? '${location.latitude!.toStringAsFixed(5)}, '
                                '${location.longitude!.toStringAsFixed(5)}'
                          : 'Koordinat belum ditandai',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // ── Tombol petunjuk arah Google Maps (FR-04), selebar kartu ──
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onRoute,
                    icon: const Icon(Icons.directions, size: 18),
                    label: const Text('Rute ke lokasi'),
                  ),
                ),
                if (!location.hasCoordinate) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Tandai koordinat lewat GPS agar rute bisa dibuka.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu "Sesi aktif di lokasi ini" + lama berjalan (Figma M1·3b).
class _ActiveHereCard extends StatelessWidget {
  const _ActiveHereCard({required this.session});
  final SalesSession session;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
        border: Border.all(color: colorScheme.primary),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ActiveLabel(text: 'Sesi aktif di lokasi ini'),
                const SizedBox(height: 2),
                Text(
                  'Buka ${formatClock(session.openTime)} · '
                  'rencana tutup ${formatClock(session.plannedCloseTime)}',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatDuration(session.duration(DateTime.now())),
                style: textTheme.titleMedium,
              ),
              Text('berjalan', style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bar bawah bergaris atas (sama seperti form lokasi).
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}
