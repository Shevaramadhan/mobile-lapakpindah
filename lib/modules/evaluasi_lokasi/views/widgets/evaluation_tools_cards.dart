import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import 'evaluation_card.dart';

/// Kartu aksi ekspor & bagikan laporan evaluasi ke PDF (FR-19).
class ExportPdfCard extends StatelessWidget {
  const ExportPdfCard({
    super.key,
    required this.periodLabel,
    required this.isExporting,
    required this.onExport,
  });

  final String periodLabel;
  final bool isExporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return EvaluationCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.lg),
        onTap: isExporting ? null : onExport,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: AppSpacing.lg,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.successContainer,
                  borderRadius: BorderRadius.circular(
                    AppSpacing.borderRadiusCard,
                  ),
                ),
                child: const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ekspor Laporan PDF',
                      style: textTheme.titleSmall?.copyWith(fontSize: 14),
                    ),
                    Text(
                      isExporting
                          ? 'Menyusun dokumen PDF...'
                          : 'Simpan & bagikan rapor periode $periodLabel.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (isExporting)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusCard,
                    ),
                  ),
                  child: Icon(
                    Icons.download_outlined,
                    color: colorScheme.onPrimary,
                    size: 18,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu pengaturan notifikasi lokal pengingat evaluasi mingguan (FR-20).
class WeeklyReminderCard extends StatelessWidget {
  const WeeklyReminderCard({
    super.key,
    required this.enabled,
    required this.isUpdating,
    required this.onToggle,
    required this.onTestPreview,
  });

  final bool enabled;
  final bool isUpdating;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTestPreview;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return EvaluationCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusCard,
                    ),
                  ),
                  child: Icon(
                    Icons.notifications_active_outlined,
                    color: colorScheme.onSurface,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengingat Mingguan',
                        style: textTheme.titleSmall?.copyWith(fontSize: 14),
                      ),
                      Text(
                        'Setiap Minggu, pukul 21:00 WIB',
                        style: textTheme.labelMedium?.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Switch(value: enabled, onChanged: isUpdating ? null : onToggle),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onTestPreview,
                icon: const Icon(Icons.notifications_outlined, size: 15),
                label: const Text(
                  'Tes Notifikasi',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
