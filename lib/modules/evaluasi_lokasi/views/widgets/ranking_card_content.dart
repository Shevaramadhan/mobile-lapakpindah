import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../view_models/evaluation_view_model.dart';

/// Isi visual kartu peringkat lokasi; bingkai kartu dibuat layar Evaluasi (FR-16).
class RankingCardContent extends StatelessWidget {
  const RankingCardContent({super.key, required this.vm});
  final EvaluationViewModel vm;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final ranked = vm.rankings.where((r) => r.hasSessions).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Peringkat Lokasi',
                  style: textTheme.titleSmall?.copyWith(fontSize: 14),
                ),
              ),
              Text(
                'LABA RATA-RATA',
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (ranked.isEmpty)
            SizedBox(
              height: 98,
              child: Center(
                child: Text(
                  'Belum ada sesi selesai untuk dibandingkan.',
                  style: textTheme.bodySmall,
                ),
              ),
            )
          else
            for (var i = 0; i < ranked.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Divider(height: 1),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(
                  AppSpacing.borderRadiusCard,
                ),
                onTap: () => vm.selectLocation(ranked[i].locationId),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: ranked[i].locationId == vm.selectedLocationId
                      ? BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.35,
                          ),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.borderRadiusCard,
                          ),
                        )
                      : null,
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == 0
                              ? AppColors.warningContainer
                              : colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.borderRadiusCard,
                          ),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: textTheme.titleSmall?.copyWith(
                            fontSize: 14,
                            color: i == 0
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ranked[i].locationName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${ranked[i].sessionCount} sesi',
                              style: textTheme.labelMedium?.copyWith(
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatCompactRupiah(
                              ranked[i].averageProfitPerSession,
                            ),
                            style: textTheme.titleSmall?.copyWith(
                              fontSize: 14,
                              color: i == 0
                                  ? AppColors.success
                                  : colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            i == 0 ? 'TERTINGGI' : 'PER SESI',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 9,
                              color: i == 0
                                  ? AppColors.success
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }
}
