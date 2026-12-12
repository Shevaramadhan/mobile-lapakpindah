import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/views/widgets/dashboard_card.dart';

/// Hero Card estimasi bersih hari ini: gradien hangat + badge balik modal + penjualan/pengeluaran.
class NetEstimateCard extends StatelessWidget {
  const NetEstimateCard({super.key, required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isBreakEven = summary.isBreakEven;

    return DashboardCard(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primaryContainer.withValues(alpha: 0.72),
              colorScheme.surface,
            ],
            stops: const [0.0, 0.72],
          ),
        ),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Judul + badge pill balik modal (FR-14) ──
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Estimasi Bersih Hari Ini',
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isBreakEven
                        ? AppColors.successContainer
                        : colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusPill,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isBreakEven
                            ? Icons.check_circle_rounded
                            : Icons.schedule_rounded,
                        size: 13,
                        color: isBreakEven
                            ? AppColors.success
                            : colorScheme.error,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isBreakEven ? 'Sudah balik modal' : 'Belum balik modal',
                        style: textTheme.labelSmall?.copyWith(
                          color: isBreakEven
                              ? AppColors.success
                              : colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── Nominal estimasi bersih ──
            Text(
              formatRupiah(summary.netProfit),
              style: textTheme.headlineMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // ── Penjualan | Pengeluaran dalam panel ringan ──
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colorScheme.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(AppSpacing.borderRadius),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _AmountColumn(
                        icon: Icons.arrow_upward_rounded,
                        label: 'Penjualan',
                        amount: summary.totalSales,
                        color: AppColors.success,
                      ),
                    ),
                    const VerticalDivider(width: AppSpacing.lg),
                    Expanded(
                      child: _AmountColumn(
                        icon: Icons.arrow_downward_rounded,
                        label: 'Pengeluaran',
                        amount: summary.totalExpense,
                        color: colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu kolom label + nominal (hanya dipakai di kartu estimasi).
class _AmountColumn extends StatelessWidget {
  const _AmountColumn({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
  });

  final IconData icon;
  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          formatRupiah(amount),
          style: textTheme.titleSmall?.copyWith(color: color),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
