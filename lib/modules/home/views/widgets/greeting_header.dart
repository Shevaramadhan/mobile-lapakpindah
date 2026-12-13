import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';

class GreetingHeader extends StatelessWidget {
  const GreetingHeader({
    super.key,
    required this.userName,
    required this.isSessionActive,
  });

  final String userName;
  final bool isSessionActive;

  @override
  Widget build(BuildContext context) {

    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Halo, $userName', style: textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(
                isSessionActive ? 'Lapak sedang buka' : 'Lapak sedang tutup',
                style: textTheme.titleLarge,
              ),
            ],
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSessionActive
                ? AppColors.successContainer
                : colorScheme.surfaceContainer,
            border: Border.all(
              color: isSessionActive
                  ? AppColors.success.withValues(alpha: 0.25)
                  : colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(AppSpacing.borderRadius),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.circle,
                size: 8,

                color: isSessionActive
                    ? AppColors.success
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                isSessionActive ? 'Sesi aktif' : 'Tidak ada sesi',
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isSessionActive
                      ? AppColors.success
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
