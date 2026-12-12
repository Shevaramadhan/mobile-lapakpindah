import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';

/// Bagian "Koordinat lokasi" di form lokasi (Figma M1·2, FR-02).
///
/// Sebelum koordinat diambil: kotak berisi pesan "Peta belum tersedia".
/// Setelah diambil: peta OpenStreetMap (`LocationMap`) + angka lat/lng.
/// Widget ini hanya menampilkan; pengambilan GPS dikerjakan ViewModel.
class CoordinateSection extends StatelessWidget {
  const CoordinateSection({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.isLocating,
    required this.onTakeLocation,
  });

  /// Koordinat yang sudah diambil; null jika belum.
  final double? latitude;
  final double? longitude;

  /// true selama GPS sedang mencari (tombol menampilkan loading).
  final bool isLocating;

  /// Dipanggil saat tombol "Ambil lokasi saat ini" ditekan.
  /// null = tombol nonaktif (misal saat form sedang disimpan).
  final VoidCallback? onTakeLocation;

  bool get _hasCoordinate => latitude != null && longitude != null;

  @override
  Widget build(BuildContext context) {
    // Gaya teks & warna dari tema (app_theme.dart)
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Koordinat lokasi', style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm),

        // ── Kotak peta ──
        Card(
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 180, // sama dengan peta di Detail Lokasi
            child: _hasCoordinate
                ? LocationMap(
                    // Key ikut koordinat: saat diambil ulang, peta dibuat
                    // ulang agar langsung berpindah ke titik baru.
                    key: ValueKey('$latitude,$longitude'),
                    latitude: latitude!,
                    longitude: longitude!,
                  )
                : Container(
                    color: colorScheme.surfaceContainer,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    // Kata-katanya bukan "gagal dimuat" agar tidak terbaca
                    // sebagai error.
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.map_outlined,
                          size: 32,
                          color: colorScheme.outline,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Peta belum tersedia',
                          style: textTheme.labelLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Peta akan tampil setelah koordinat diambil lewat GPS',
                          style: textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // ── Angka koordinat (5 angka di belakang koma ≈ ketelitian 1 meter) ──
        if (_hasCoordinate) ...[
          Text(
            'Lat ${latitude!.toStringAsFixed(5)}, '
            'Lng ${longitude!.toStringAsFixed(5)}',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // ── Tombol ambil lokasi (gaya dari outlinedButtonTheme) ──
        OutlinedButton.icon(
          // Nonaktif saat GPS mencari agar tidak terketuk dua kali
          onPressed: isLocating ? null : onTakeLocation,
          icon: isLocating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location, size: 18),
          label: Text(
            isLocating
                ? 'Mencari lokasi…'
                : _hasCoordinate
                ? 'Ambil ulang lokasi'
                : 'Ambil lokasi saat ini',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // ── Teks bantuan ──
        Text(
          'Tekan saat kamu berada di tempat jualan. Koordinat boleh dikosongkan.',
          style: textTheme.bodySmall,
        ),
      ],
    );
  }
}
