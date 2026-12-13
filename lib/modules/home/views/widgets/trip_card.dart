import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';
import 'package:lapakpindah/modules/home/views/widgets/dashboard_card.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/trip_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/trip_route_panel.dart';

/// Kartu perjalanan ke lokasi (FR-04): tampil di Beranda saat belum ada
/// lapak yang buka dan pengguna menekan "Rute ke lokasi" di Detail Lokasi.
///
/// - Menuju  : peta + titik biru + garis rute, jarak & waktu,
///             tombol "Lihat lokasi" & "Hentikan rute".
/// - Sudah tiba: peta tetap tampil (GPS sudah berhenti),
///             tombol "Buka lapak" & "Selesai".
///
/// "Lihat lokasi"/"Buka lapak" membuka Detail Lokasi tujuan: lapak tetap
/// dibuka dari sana (tombol "Buka lapak di sini"), sama seperti sekarang.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.onOpenLocation,
    this.mapHeight = 140,
  });

  final TripViewModel trip;

  /// Dipanggil tombol "Lihat lokasi" / "Buka lapak": buka Detail Lokasi.
  final VoidCallback onOpenLocation;

  /// Tinggi peta responsif, sama dengan kartu lapak aktif.
  final double mapHeight;

  @override
  Widget build(BuildContext context) {
    final target = trip.target;
    if (target == null || !target.hasCoordinate) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final arrived = trip.status == TripStatus.arrived;

    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Peta: posisi pengguna + garis rute ke lapak ──
          SizedBox(
            height: mapHeight,
            child: LocationMap(
              // Tujuan berubah → peta dibuat ulang di titik baru
              key: ValueKey(
                'trip-${target.id}-${target.latitude},${target.longitude}',
              ),
              latitude: target.latitude!,
              longitude: target.longitude!,
              userPosition: trip.position,
              routePoints: trip.route?.points,
              routeIsStraight: trip.route?.isStraightLine ?? false,
            ),
          ),
          const Divider(), // warna & tebal dari dividerTheme
          // ── Tujuan, jarak/status, tombol ──
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (arrived)
                  TripArrivedMessage(text: 'Kamu sudah tiba di ${target.name}')
                else ...[
                  Text(
                    'Menuju ${target.name}',
                    style: textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  TripSummaryRow(trip: trip),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: arrived
                          // Gaya tombol dari filledButtonTheme
                          ? FilledButton(
                              onPressed: onOpenLocation,
                              child: const Text('Buka lapak'),
                            )
                          : OutlinedButton(
                              onPressed: onOpenLocation,
                              child: const Text('Lihat lokasi'),
                            ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: trip.stop,
                        child: Text(arrived ? 'Selesai' : 'Hentikan rute'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
