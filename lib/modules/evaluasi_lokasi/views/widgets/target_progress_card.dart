import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../models/profit_target.dart';
import '../../view_models/evaluation_view_model.dart';
import 'evaluation_card.dart';

/// Kartu progres pencapaian target laba per sesi (FR-18).
class TargetProgressCard extends StatelessWidget {
  const TargetProgressCard({
    super.key,
    required this.vm,
    required this.onEditTarget,
    required this.onDeleteTarget,
  });

  final EvaluationViewModel vm;
  final void Function(String? locationId) onEditTarget;
  final void Function(ProfitTarget target, String locationName) onDeleteTarget;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final id = vm.selectedLocationId;
    final target = id == null ? null : vm.targetFor(id);
    final average = id == null ? null : vm.averageFor(id);
    final achieved =
        target != null && average != null && average >= target.amount;
    final locationName = vm.selectedLocationName ?? '';

    return EvaluationCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Target Laba per Sesi',
                    style: textTheme.titleSmall?.copyWith(fontSize: 14),
                  ),
                ),
                if (target != null && average != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: achieved
                          ? AppColors.successContainer
                          : AppColors.warningContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      achieved ? 'Tercapai' : 'Belum tercapai',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 9,
                        color: achieved
                            ? AppColors.success
                            : colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (target == null)
              Text(
                'Belum ada target untuk lokasi ini.',
                style: textTheme.bodyMedium?.copyWith(fontSize: 13),
              )
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    average == null
                        ? 'Belum ada riwayat'
                        : formatRupiah(average),
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        'dari ${formatCompactRupiah(target.amount.toDouble())}',
                        style: textTheme.labelMedium?.copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: average == null
                    ? 0
                    : (average / target.amount).clamp(0, 1),
                minHeight: 8,
                backgroundColor: colorScheme.surfaceContainer,
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(999),
                semanticsLabel: 'Pencapaian target laba per sesi',
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  TextButton.icon(
                    onPressed: vm.deleting ? null : () => onEditTarget(id),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text(
                      'Ubah Target',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: vm.deleting
                        ? null
                        : () => onDeleteTarget(target, locationName),
                    icon: const Icon(Icons.delete_outline, size: 15),
                    label: Text(
                      vm.deleting ? 'Menghapus...' : 'Hapus Target',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kartu pintu masuk ke form Kelola Target (FR-18).
class ManageTargetCard extends StatelessWidget {
  const ManageTargetCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return EvaluationCard(
      backgroundColor: AppColors.warningContainer.withValues(alpha: 0.45),
      borderColor: colorScheme.outlineVariant,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(
                    AppSpacing.borderRadiusCard,
                  ),
                ),
                child: Icon(
                  Icons.track_changes,
                  color: colorScheme.onPrimaryContainer,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kelola Target',
                      style: textTheme.titleSmall?.copyWith(fontSize: 14),
                    ),
                    Text(
                      'Atur target baru untuk pantau performa.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(
                    AppSpacing.borderRadiusCard,
                  ),
                ),
                child: Icon(
                  Icons.chevron_right,
                  color: colorScheme.onPrimary,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
