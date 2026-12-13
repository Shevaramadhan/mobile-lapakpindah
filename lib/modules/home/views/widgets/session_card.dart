import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/views/widgets/dashboard_card.dart';

String _formatTime(DateTime? time) =>
    time == null ? '-' : DateFormat('HH.mm').format(time);

class ActiveSessionCard extends StatelessWidget {
  const ActiveSessionCard({
    super.key,
    required this.summary,
    required this.onClose,
    this.mapHeight = 140,
  });

  final DashboardSummary summary;

  final VoidCallback onClose;

  final double mapHeight;

  @override
  Widget build(BuildContext context) {

    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [

          SizedBox(
            height: mapHeight,
            child: summary.hasCoordinate
                ? LocationMap(
                    latitude: summary.latitude!,
                    longitude: summary.longitude!,
                  )
                : Container(
                    color: colorScheme.surfaceContainer,
                    alignment: Alignment.center,
                    child: Text(
                      'Koordinat lokasi belum ditandai',
                      style: textTheme.bodySmall,
                    ),
                  ),
          ),
          const Divider(),

          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.locationName ?? '-',
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Buka ${_formatTime(summary.openTime)} · '
                        'rencana tutup ${_formatTime(summary.plannedCloseTime)}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),

                OutlinedButton(
                  onPressed: onClose,
                  child: const Text('Tutup lapak'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ClosedSessionCard extends StatelessWidget {
  const ClosedSessionCard({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DashboardCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Belum ada sesi jualan', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Buka lapak di sebuah lokasi untuk mulai mencatat penjualan dan biaya.',
            style: textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),

          FilledButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.store),
            label: const Text('Buka lapak'),
          ),
        ],
      ),
    );
  }
}
