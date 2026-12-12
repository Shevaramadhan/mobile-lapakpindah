import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../models/profit_series.dart';
import '../../view_models/evaluation_view_model.dart';
import 'profit_trend_chart.dart';

/// Isi visual kartu tren laba; pilihan periode mengubah data dan grouping (FR-17).
class TrendCardContent extends StatelessWidget {
  const TrendCardContent({super.key, required this.vm});
  final EvaluationViewModel vm;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tren Laba',
                      style: textTheme.titleSmall?.copyWith(fontSize: 14),
                    ),
                    Text(switch (vm.period) {
                      EvaluationPeriod.week => '7 hari terakhir',
                      EvaluationPeriod.month => 'Bulan ini',
                      EvaluationPeriod.all => 'Semua riwayat',
                    }, style: textTheme.labelMedium?.copyWith(fontSize: 10)),
                  ],
                ),
              ),
              PopupMenuButton<EvaluationPeriod>(
                initialValue: vm.period,
                onSelected: vm.selectPeriod,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: EvaluationPeriod.week,
                    child: Text('Minggu Ini'),
                  ),
                  PopupMenuItem(
                    value: EvaluationPeriod.month,
                    child: Text('Bulan Ini'),
                  ),
                  PopupMenuItem(
                    value: EvaluationPeriod.all,
                    child: Text('Semua Riwayat'),
                  ),
                ],
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    border: Border.all(color: colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusCard,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        switch (vm.period) {
                          EvaluationPeriod.week => 'Minggu Ini',
                          EvaluationPeriod.month => 'Bulan Ini',
                          EvaluationPeriod.all => 'Semua',
                        },
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (vm.points.isEmpty)
            SizedBox(
              height: 180,
              child: Center(
                child: Text(
                  'Belum ada sesi selesai pada periode ini.',
                  style: textTheme.bodySmall,
                ),
              ),
            )
          else ...[
            _TrendHighlights(points: vm.points),
            const SizedBox(height: AppSpacing.md),
            ProfitTrendChart(points: vm.points, grouping: vm.grouping),
          ],
        ],
      ),
    );
  }
}

/// Chip ringkas nilai puncak & terbaru agar grafik langsung terbaca sekilas.
class _TrendHighlights extends StatelessWidget {
  const _TrendHighlights({required this.points});

  final List<ProfitPoint> points;

  @override
  Widget build(BuildContext context) {
    final peak = points.map((p) => p.profit).reduce(math.max);
    final latest = points.last.profit;

    return Row(
      children: [
        Expanded(
          child: _MetricPill(
            label: 'Tertinggi',
            value: formatCompactRupiah(peak.toDouble()),
            positive: peak >= 0,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MetricPill(
            label: 'Periode terakhir',
            value: formatCompactRupiah(latest.toDouble()),
            positive: latest >= 0,
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.positive,
  });

  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppSpacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.labelMedium?.copyWith(fontSize: 10)),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontSize: 13,
              color: positive ? AppColors.success : colorScheme.error,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
