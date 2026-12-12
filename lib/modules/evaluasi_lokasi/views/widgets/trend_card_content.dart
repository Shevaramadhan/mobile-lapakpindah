import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../models/profit_series.dart';
import '../../view_models/evaluation_view_model.dart';
import 'profit_trend_chart.dart';

/// Isi visual kartu tren laba sesuai desain Figma; pilihan periode mengubah data dan grouping (FR-17).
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
          else
            ProfitTrendChart(points: vm.points, grouping: vm.grouping),
        ],
      ),
    );
  }
}
