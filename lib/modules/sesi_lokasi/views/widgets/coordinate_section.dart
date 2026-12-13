import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';

class CoordinateSection extends StatelessWidget {
  const CoordinateSection({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.isLocating,
    required this.onTakeLocation,
  });

  final double? latitude;
  final double? longitude;

  final bool isLocating;

  final VoidCallback? onTakeLocation;

  bool get _hasCoordinate => latitude != null && longitude != null;

  @override
  Widget build(BuildContext context) {

    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Koordinat lokasi', style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm),

        Card(
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 180,
            child: _hasCoordinate
                ? LocationMap(

                    key: ValueKey('$latitude,$longitude'),
                    latitude: latitude!,
                    longitude: longitude!,
                  )
                : Container(
                    color: colorScheme.surfaceContainer,
                    padding: const EdgeInsets.all(AppSpacing.lg),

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

        if (_hasCoordinate) ...[
          Text(
            'Lat ${latitude!.toStringAsFixed(5)}, '
            'Lng ${longitude!.toStringAsFixed(5)}',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        OutlinedButton.icon(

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

        Text(
          'Tekan saat kamu berada di tempat jualan. Koordinat boleh dikosongkan.',
          style: textTheme.bodySmall,
        ),
      ],
    );
  }
}
