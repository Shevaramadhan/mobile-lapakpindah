import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../sesi_lokasi/models/location.dart';
import 'evaluation_widgets.dart';

/// Dropdown lokasi jualan untuk form target laba (FR-18) dengan validasi [FormField].
class LocationTargetSelector extends StatelessWidget {
  const LocationTargetSelector({
    super.key,
    required this.locations,
    required this.selectedLocationId,
    required this.enabled,
    required this.onSelected,
  });

  final List<Location> locations;
  final String? selectedLocationId;
  final bool enabled;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return FormField<String>(
      key: ValueKey(selectedLocationId),
      initialValue: selectedLocationId,
      validator: (id) => id == null ? 'Pilih lokasi terlebih dahulu' : null,
      builder: (field) => LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PopupMenuButton<String>(
              enabled: enabled,
              tooltip: 'Pilih lokasi jualan',
              position: PopupMenuPosition.under,
              offset: const Offset(0, 4),
              color: colorScheme.surface,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  AppSpacing.borderRadiusCard,
                ),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                maxWidth: constraints.maxWidth,
                maxHeight: 240,
              ),
              onSelected: (id) {
                field.didChange(id);
                onSelected(id);
              },
              itemBuilder: (_) => [
                for (final location in locations)
                  PopupMenuItem<String>(
                    value: location.id,
                    height: 42,
                    child: Row(
                      children: [
                        const EvaluationAsset('form_imgcontainer'),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            location.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (field.value == location.id)
                          Icon(
                            Icons.check,
                            size: 16,
                            color: colorScheme.onPrimaryContainer,
                          ),
                      ],
                    ),
                  ),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(
                    AppSpacing.borderRadiusCard,
                  ),
                  border: Border.all(
                    color: field.hasError
                        ? colorScheme.error
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    const EvaluationAsset('form_imgcontainer'),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        locations
                                .where((location) => location.id == field.value)
                                .firstOrNull
                                ?.name ??
                            'Pilih lokasi jualan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: field.value == null
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const EvaluationAsset('form_chevron'),
                  ],
                ),
              ),
            ),
            if (field.hasError) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.md),
                child: Text(
                  field.errorText!,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pilihan cepat nominal target laba memakai [ChoiceChip] Material 3.
class QuickAmountChips extends StatelessWidget {
  const QuickAmountChips({
    super.key,
    required this.currentAmountText,
    required this.enabled,
    required this.onSelectAmount,
  });

  static const Map<int, String> presets = {
    500000: '500rb',
    1000000: '1jt',
    2000000: '2jt',
    5000000: '5jt',
  };

  final String currentAmountText;
  final bool enabled;
  final ValueChanged<int> onSelectAmount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final parsed = Validators.parseRupiah(currentAmountText);

    return Row(
      children: [
        for (final entry in presets.entries) ...[
          if (entry.key != presets.keys.first)
            const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: SizedBox(
              height: 44,
              child: ChoiceChip(
                label: Center(
                  child: Text(entry.value, style: textTheme.labelLarge),
                ),
                selected: parsed == entry.key,
                showCheckmark: false,
                labelPadding: EdgeInsets.zero,
                padding: EdgeInsets.zero,
                onSelected: enabled ? (_) => onSelectAmount(entry.key) : null,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Penanda bahwa target laba berlaku untuk setiap sesi jualan.
class TargetPeriodBadge extends StatelessWidget {
  const TargetPeriodBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border.all(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.onPrimaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.borderRadius),
        ),
        child: Text(
          'Setiap sesi jualan',
          style: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onPrimary,
          ),
        ),
      ),
    );
  }
}

/// Petunjuk nominal minimal ketika input belum memenuhi batas Rp 100.000.
class TargetMinAmountHint extends StatelessWidget {
  const TargetMinAmountHint({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border.all(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            size: 16,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Target minimal Rp 100.000 untuk setiap sesi jualan.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner umpan balik singkat sebelum berpindah ke layar hasil simpan.
class TargetSuccessBanner extends StatelessWidget {
  const TargetSuccessBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success,
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: colorScheme.onPrimary, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Target berhasil disimpan!',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onPrimary,
              ),
            ),
          ),
          Text(
            'Baru saja',
            style: textTheme.labelMedium?.copyWith(
              color: colorScheme.onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tampilan kosong ketika belum ada lokasi jualan yang terdaftar.
class EmptyLocationsTargetView extends StatelessWidget {
  const EmptyLocationsTargetView({super.key, required this.onAddLocation});

  final VoidCallback onAddLocation;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const EmptyView(
        message: 'Belum ada lokasi. Tambahkan lokasi jualan sebelum mengatur target.',
        icon: Icons.location_off_outlined,
      ),
      FilledButton.icon(
        onPressed: onAddLocation,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Tambah Lokasi'),
      ),
    ],
  );
}
