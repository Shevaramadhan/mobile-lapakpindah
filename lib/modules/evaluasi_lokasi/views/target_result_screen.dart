import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/format_rupiah.dart';
import '../models/profit_target.dart';
import 'widgets/evaluation_widgets.dart';

/// Pop-up modal sukses FR-18 dengan latar belakang blur ([BackdropFilter]).
///
/// Menampilkan satu kali umpan balik berhasil (tanpa banner ganda di form)
/// di atas layar form yang diburamkan, tetap memakai Named Route `AppRoutes.targetResult`
/// dan mengembalikan [TargetResultAction] lewat `Navigator.pop`.
class TargetResultScreen extends StatelessWidget {
  const TargetResultScreen({super.key, required this.saved});
  final SavedTarget saved;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Latar belakang form di belakang diburamkan agar fokus penuh pada pop-up sukses.
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: Container(color: Colors.black.withValues(alpha: 0.36)),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.xl,
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.5,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const EvaluationAsset('result_store'),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'LapakPindah',
                                style: textTheme.titleSmall,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.successContainer,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.borderRadiusPill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CircleAvatar(
                                    radius: 3,
                                    backgroundColor: AppColors.success,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Tersimpan',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Center(
                          child: Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: AppColors.successContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 54,
                              height: 54,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const EvaluationAsset('result_check'),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Target Disimpan!',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Target laba berhasil disimpan dan langsung digunakan untuk memantau evaluasi lokasi.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _panel(
                          context,
                          Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'RINGKASAN DATA',
                                      style: textTheme.labelSmall?.copyWith(
                                        letterSpacing: 0.4,
                                        color: colorScheme.outline,
                                      ),
                                    ),
                                  ),
                                  const EvaluationAsset('result_receipt'),
                                ],
                              ),
                              const Divider(height: 14),
                              _row(context, 'Lokasi', saved.locationName),
                              const Divider(height: 14),
                              _row(
                                context,
                                'Target Baru',
                                formatRupiah(saved.target.amount.toDouble()),
                                emphasis: true,
                              ),
                              const Divider(height: 14),
                              _row(context, 'Berlaku untuk', 'Setiap sesi'),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          height: 50,
                          child: FilledButton(
                            onPressed: () => Navigator.pop(
                              context,
                              TargetResultAction.dashboard,
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Kembali ke Evaluasi',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                SizedBox(width: AppSpacing.sm),
                                EvaluationAsset('result_edit'),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(
                              context,
                              TargetResultAction.another,
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const EvaluationAsset('result_trend'),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    'Atur Target Lain',
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Bingkai ringkasan data di dalam pop-up modal.
  Widget _panel(BuildContext context, Widget child) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: child,
    );
  }

  /// Label dan nilai target yang dibaca dari [SavedTarget].
  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool emphasis = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(fontSize: 13),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: emphasis
                ? textTheme.titleMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                  )
                : textTheme.titleSmall?.copyWith(fontSize: 14),
          ),
        ),
      ],
    );
  }
}
