import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';

Future<TimeOfDay?> pickTime24h(
  BuildContext context, {
  required TimeOfDay initialTime,
  required String helpText,
}) {
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,

    hourLabelText: 'Jam',
    minuteLabelText: 'Menit',
    confirmText: 'OK',
    cancelText: 'Batal',
    initialEntryMode: TimePickerEntryMode.inputOnly,
    builder: (context, child) => MediaQuery(

      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
}

class TimeField extends StatelessWidget {
  const TimeField({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final editable = onTap != null;
    final radius = BorderRadius.circular(AppSpacing.borderRadius);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        Material(

          color: editable ? colorScheme.surface : colorScheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: editable ? colorScheme.primary : colorScheme.outline,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: SizedBox(
              height: AppSpacing.inputHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        style: textTheme.titleMedium?.copyWith(
                          color: editable
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (editable)
                      Icon(Icons.schedule, color: colorScheme.primary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
