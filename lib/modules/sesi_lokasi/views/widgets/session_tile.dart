import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';

/// "06.05 – 10.40" atau "06.10 – sekarang" untuk sesi yang masih berjalan.
String sessionTimeRange(SalesSession session) {
  final close = session.closeTime;
  final end = close == null ? 'sekarang' : formatClock(close);
  return '${formatClock(session.openTime)} – $end';
}

/// Kartu satu sesi di Riwayat Sesi (Figma M1·6): nama lokasi, tanggal,
/// rentang jam, durasi / chip "Aktif", dan tombol pensil untuk koreksi jam.
class SessionTile extends StatelessWidget {
  const SessionTile({
    super.key,
    required this.session,
    required this.locationName,
    required this.onEdit,
  });

  final SalesSession session;
  final String locationName;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      // Sesi aktif diberi garis oranye agar menonjol
      shape: session.isActive
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
              side: BorderSide(color: colorScheme.primary),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            // ── Lokasi & tanggal ──
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    locationName,
                    style: textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(formatDay(session.openTime), style: textTheme.bodySmall),
                ],
              ),
            ),

            // ── Jam & durasi ──
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(sessionTimeRange(session), style: textTheme.titleSmall),
                const SizedBox(height: 2),
                session.isActive
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successContainer,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          'Aktif',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.success,
                          ),
                        ),
                      )
                    : Text(
                        formatDuration(session.duration(DateTime.now())),
                        style: textTheme.bodySmall,
                      ),
              ],
            ),
            const SizedBox(width: AppSpacing.sm),

            // ── Tombol koreksi jam ──
            IconButton.filledTonal(
              tooltip: 'Koreksi jam',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
