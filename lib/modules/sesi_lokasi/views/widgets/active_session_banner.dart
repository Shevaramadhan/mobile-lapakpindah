import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';

class ActiveSessionBanner extends StatelessWidget {
  const ActiveSessionBanner({
    super.key,
    required this.session,
    required this.locationName,
    required this.onClose,
  });

  final SalesSession? session;
  final String locationName;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final active = session;

    if (active == null) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Belum ada sesi berjalan', style: textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    'Pilih lokasi, lalu tekan "Buka lapak" untuk mulai.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ActiveLabel(text: 'Sesi aktif'),
                const SizedBox(height: 2),
                Text(
                  locationName,
                  style: textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Buka ${formatClock(active.openTime)} · '
                  'rencana tutup ${formatClock(active.plannedCloseTime)}',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton(onPressed: onClose, child: const Text('Tutup lapak')),
        ],
      ),
    );
  }
}

class ActiveLabel extends StatelessWidget {
  const ActiveLabel({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppColors.success,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppColors.success),
        ),
      ],
    );
  }
}
