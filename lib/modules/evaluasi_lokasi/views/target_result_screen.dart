import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/format_rupiah.dart';
import '../models/profit_target.dart';
import 'widgets/evaluation_widgets.dart';

/// Feedback sukses FR-18; semua nilai berasal dari [SavedTarget] yang dikirim form.
///
/// Memakai token tema global (`Theme.of(context).colorScheme` & `.textTheme`)
/// sesuai standar Material 3.
class TargetResultScreen extends StatelessWidget {
  const TargetResultScreen({super.key, required this.saved});
  final SavedTarget saved;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const EvaluationAsset('result_store'),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('LapakPindah', style: textTheme.titleSmall),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircleAvatar(
                              radius: 3,
                              backgroundColor: AppColors.success,
                            ),
                            const SizedBox(width: 4),
                            Text('Tersimpan', style: textTheme.labelMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: AppColors.successContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const EvaluationAsset('result_check'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Target Disimpan!',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Target laba berhasil disimpan dan langsung digunakan untuk memantau evaluasi lokasi.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xl),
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
                        const Divider(height: 16),
                        _row(
                          context,
                          'Target Baru',
                          formatRupiah(saved.target.amount.toDouble()),
                          emphasis: true,
                        ),
                        const Divider(height: 16),
                        _row(context, 'Berlaku untuk', 'Setiap sesi'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  _panel(
                    context,
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.accentLight,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.borderRadiusCard,
                            ),
                          ),
                          child: const EvaluationAsset('result_arrow'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Target Laba per Sesi',
                                style: textTheme.labelMedium,
                              ),
                              Text(
                                formatRupiah(saved.target.amount.toDouble()),
                                style: textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.borderRadius,
                            ),
                            border: Border.all(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            '1 Sesi',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                    background: colorScheme.surfaceContainer,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      // Result dashboard menutup halaman hasil menuju form.
                      onPressed: () =>
                          Navigator.pop(context, TargetResultAction.dashboard),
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
                    height: 56,
                    child: OutlinedButton(
                      // Result another meminta form dibersihkan untuk target lain.
                      onPressed: () =>
                          Navigator.pop(context, TargetResultAction.another),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const EvaluationAsset('result_trend'),
                          const SizedBox(width: AppSpacing.sm),
                          Text('Atur Target Lain', style: textTheme.titleSmall),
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
    );
  }

  /// Bingkai ringkasan agar dua kelompok data punya gaya yang sama.
  Widget _panel(BuildContext context, Widget child, {Color? background}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: background ?? colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
        border: Border.all(color: colorScheme.outlineVariant),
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
