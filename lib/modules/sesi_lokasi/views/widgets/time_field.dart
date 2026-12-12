import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';

/// Jendela pilih jam untuk Modul 1: hanya mode ketik ([TimePickerEntryMode.inputOnly])
/// dan selalu format 24 jam ala Indonesia (17.40, bukan 5:40 PM), apa pun setelan HP.
/// Dipakai lembar Buka Lapak (rencana jam tutup) dan Tutup Lapak / Koreksi Jam.
/// Hasil: jam pilihan pengguna, atau null jika dibatalkan.
Future<TimeOfDay?> pickTime24h(
  BuildContext context, {
  required TimeOfDay initialTime,
  required String helpText,
}) {
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,
    // Tulisan bawaan Flutter (bahasa Inggris) diganti ke bahasa Indonesia
    hourLabelText: 'Jam',
    minuteLabelText: 'Menit',
    confirmText: 'OK',
    cancelText: 'Batal',
    initialEntryMode: TimePickerEntryMode.inputOnly, // hanya ketik, tanpa jam bulat
    builder: (context, child) => MediaQuery(
      // Paksa format 24 jam (tanpa AM/PM)
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
}

/// Kotak jam berlabel di lembar Buka Lapak (Figma M1·4).
/// - [onTap] null  → hanya tampil (misal "Jam buka (otomatis)").
/// - [onTap] diisi → bisa diketuk untuk memilih jam (ikon jam di kanan).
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
          // Kotak otomatis berlatar abu, kotak yang bisa diubah berlatar putih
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
