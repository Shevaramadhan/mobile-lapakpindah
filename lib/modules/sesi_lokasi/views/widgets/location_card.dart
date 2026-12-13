import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';

/// Kartu satu lokasi di Daftar Lokasi (Figma M1·1).
/// Bentuk kartu (putih, garis, sudut 8) dari cardTheme di app_theme.dart.
class LocationCard extends StatelessWidget {
  const LocationCard({
    super.key,
    required this.location,
    required this.sessionSummary,
    required this.isOpen,
    this.isHeadingHere = false,
    required this.onTap,
  });

  final Location location;

  /// Ringkasan sesi, misal "4 sesi · terakhir hari ini".
  final String sessionSummary;

  /// true jika lapak sedang buka di lokasi ini (chip "Sedang buka").
  final bool isOpen;

  /// true jika sedang dalam perjalanan ke lokasi ini (chip "Menuju ke sini",
  /// FR-04).
  final bool isHeadingHere;

  /// Dipanggil saat kartu diketuk (buka Detail Lokasi).
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Gaya teks & warna dari tema
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    // Chip status: selalu di baris sendiri, di bawah ringkasan sesi
    final chips = [
      // Chip hijau: lapak sedang buka di sini (FR-03)
      if (isOpen)
        _Chip(
          label: 'Sedang buka',
          background: AppColors.successContainer,
          foreground: AppColors.success,
        ),
      // Chip oranye muda: sedang dalam perjalanan ke sini (FR-04)
      if (isHeadingHere)
        _Chip(
          label: 'Menuju ke sini',
          background: colorScheme.primaryContainer,
          foreground: colorScheme.onPrimaryContainer,
        ),
      // Chip kuning: koordinat belum diambil lewat GPS (FR-02)
      if (!location.hasCoordinate)
        _Chip(
          label: 'Koordinat belum ditandai',
          background: AppColors.warningContainer,
          foreground: colorScheme.onPrimaryContainer,
        ),
    ];

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              // ── Ikon pin dalam kotak oranye muda ──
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
                  Icons.location_on_outlined,
                  color: colorScheme.onPrimaryContainer,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.md),

              // ── Nama, catatan, status koordinat ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      location.name,
                      style: textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      location.note ?? 'Tanpa catatan',
                      style: textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // Ringkasan sesi, misal "4 sesi · terakhir hari ini"
                    Text(sessionSummary, style: textTheme.bodySmall),
                    // Chip status di baris bawahnya (Wrap: turun jika sempit)
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: chips,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label kecil berwarna di kartu lokasi.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground),
      ),
    );
  }
}
