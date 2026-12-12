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
    final items = vm.rankings;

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
          if (items.isEmpty)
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
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Divider(height: 1),
                ),
              Builder(
                builder: (context) {
                  final item = items[i];
                  final isTop = i == 0 && item.hasSessions;
                  return InkWell(
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusCard,
                    ),
                    onTap: () => vm.selectLocation(item.locationId),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: item.locationId == vm.selectedLocationId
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
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isTop
                                  ? AppColors.warningContainer
                                  : colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.borderRadius,
                              ),
                            ),
                            child: isTop
                                ? Icon(
                                    Icons.emoji_events_rounded,
                                    size: 18,
                                    color: colorScheme.onPrimaryContainer,
                                  )
                                : Text(
                                    item.hasSessions ? '${i + 1}' : '–',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontSize: 14,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.locationName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${item.sessionCount} sesi',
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
                                item.hasSessions
                                    ? formatCompactRupiah(
                                        item.averageProfitPerSession,
                                      )
                                    : 'Rp 0',
                                style: textTheme.titleSmall?.copyWith(
                                  fontSize: 14,
                                  color: isTop
                                      ? AppColors.success
                                      : item.hasSessions
                                      ? colorScheme.onSurface
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                isTop
                                    ? 'TERTINGGI'
                                    : item.hasSessions
                                    ? 'PER SESI'
                                    : 'BELUM ADA SESI',
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 9,
                                  color: isTop
                                      ? AppColors.success
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}
