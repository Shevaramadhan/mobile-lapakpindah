import 'package:flutter/material.dart';

import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';

/// Tampilan tab Biaya Tetap per lokasi (FR-08).
class FixedCostListView extends StatelessWidget {
  const FixedCostListView({
    super.key,
    required this.status,
    required this.fixedCosts,
    required this.errorMessage,
    required this.onRetry,
    required this.onAdd,
    this.onEdit,
    required this.onDelete,
  });

  final ViewStatus status;
  final List<LocationFixedCost> fixedCosts;
  final String errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onAdd;
  final ValueChanged<LocationFixedCost>? onEdit;
  final ValueChanged<LocationFixedCost> onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    if (status == ViewStatus.loading) {
      return const LoadingView(message: 'Memuat biaya tetap...');
    }
    if (status == ViewStatus.error) {
      return ErrorView(message: errorMessage, onRetry: onRetry);
    }
    if (fixedCosts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.push_pin_outlined,
                size: 40,
                color: colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Belum ada biaya tetap terdaftar.',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Tambahkan biaya tetap lokasi agar otomatis tercatat saat sesi dibuka.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Tambah biaya tetap'),
              ),
            ],
          ),
        ),
      );
    }

    final locations = <String, List<LocationFixedCost>>{};
    for (final fc in fixedCosts) {
      locations.putIfAbsent(fc.locationName, () => []).add(fc);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        96,
      ),
      children: [
        Text(
          'Biaya tetap otomatis ditambahkan ke sesi saat lapak dibuka di lokasi ini.',
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final entry in locations.entries) ...[
          Text(
            entry.key,
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final item in entry.value)
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.receipt_outlined,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.description,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(item.amount),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: 'Ubah biaya tetap',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => onEdit!(item),
                    ),
                  IconButton(
                    tooltip: 'Hapus biaya tetap',
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: Color(0xFFB91C1C),
                    ),
                    onPressed: () => onDelete(item),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Tambah biaya tetap'),
        ),
      ],
    );
  }
}
