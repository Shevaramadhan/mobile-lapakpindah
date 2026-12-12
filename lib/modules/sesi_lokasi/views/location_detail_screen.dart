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

/// Layar Detail Lokasi (Figma M1·3 & M1·3b): info lokasi, sesi aktif di sini,
/// riwayat sesi di lokasi ini, dan tombol "Buka lapak di sini" / "Tutup lapak"
/// (FR-03). Riwayat semua lokasi ada di layar Riwayat Sesi (tab Lokasi).
///
/// Tombol "Rute" & "Bagikan" (FR-04) membuka Google Maps / membagikan link
/// lokasi; nonaktif jika lokasi belum punya koordinat.
class LocationDetailScreen extends StatelessWidget {
  const LocationDetailScreen({super.key, required this.location});

  final Location location;

  // ── Event: tombol "Rute" → petunjuk arah di Google Maps (FR-04) ──
  Future<void> _openRoute(BuildContext context) async {
    final opened = await context.read<LocationViewModel>().openDirections(
      location,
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

  // ── Event: tombol "Bagikan" → kirim link Google Maps (misal ke WhatsApp) ──
  Future<void> _shareLocation(BuildContext context) async {
    final shared = await context.read<LocationViewModel>().shareLocation(
      location,
    );
    if (shared || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lokasi gagal dibagikan. Coba lagi.')),
    );
  }

  // ── Event: tombol bawah saat belum ada sesi → lembar Buka Lapak ──
  Future<void> _openSession(BuildContext context) async {
    final session = await showOpenSessionSheet(context, location);
    if (session == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Lapak di ${location.name} dibuka')));
  }

  // ── Event: tombol bawah saat sesi aktif di sini → lembar Tutup Lapak ──
  Future<void> _closeSession(BuildContext context, SalesSession active) async {
    final session = await showCloseSessionSheet(
      context,
      session: active,
      locationName: location.name,
    );
    if (session == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lapak ditutup. Sesi jualan selesai.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
          appBar: AppBar(title: const Text('Detail Lokasi')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _InfoCard(
                location: location,
                // null = tombol nonaktif (koordinat belum ditandai)
                onRoute: location.hasCoordinate
                    ? () => _openRoute(context)
                    : null,
                onShare: location.hasCoordinate
                    ? () => _shareLocation(context)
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
                    onPressed: () => _closeSession(context, active!),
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
                    onPressed: () => _openSession(context),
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
  const _InfoCard({
    required this.location,
    required this.onRoute,
    required this.onShare,
  });
  final Location location;
  final VoidCallback? onRoute;
  final VoidCallback? onShare;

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

                // ── Tombol Google Maps (FR-04), sama tinggi 48 dp ──
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onRoute,
                        icon: const Icon(Icons.directions, size: 18),
                        label: const Text('Rute'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onShare,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48), // NFR-03
                        ),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Bagikan'),
                      ),
                    ),
                  ],
                ),
                if (!location.hasCoordinate) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Tandai koordinat lewat GPS agar rute bisa dibuka '
                    'dan lokasi bisa dibagikan.',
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
