import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/trip_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';

TripViewModel? watchTrip(BuildContext context) {
  try {
    return context.watch<TripViewModel>();
  } on ProviderNotFoundException {
    return null;
  }
}

String tripSummaryText(TripViewModel trip) {
  final route = trip.route;
  return switch (trip.status) {
    TripStatus.idle => '',
    TripStatus.arrived => 'Kamu sudah tiba',
    TripStatus.starting ||
    TripStatus.enRoute when route == null => 'Menghitung rute…',
    TripStatus.starting || TripStatus.enRoute =>
      route!.isStraightLine
          ? 'Jarak garis lurus ${formatDistance(route.distanceMeters)}'
          : '${formatDistance(route.distanceMeters)} · '
                '${formatTravelTime(route.durationSeconds ?? 0)}',
  };
}

Future<void> startTripWithFeedback(
  BuildContext context,
  Location location,
) async {
  if (!context.mounted) return;
  final trip = context.read<TripViewModel>();
  final messenger = ScaffoldMessenger.of(context);

  final current = trip.isActive ? trip.target : null;
  if (current != null && current.id != location.id) {
    final replace = await _confirmReplace(context, current.name);
    if (!replace || !context.mounted) return;
  }

  final started = await trip.start(location);
  if (started) return;

  final error = trip.startError;
  if (error == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(trip.startErrorMessage!),

      action: switch (error.code) {
        LocationErrorCode.serviceDisabled => SnackBarAction(
          label: 'Pengaturan',
          onPressed: trip.openLocationSettings,
        ),
        LocationErrorCode.permissionDeniedForever => SnackBarAction(
          label: 'Buka Pengaturan',
          onPressed: trip.openAppSettings,
        ),
        LocationErrorCode.timeout ||
        LocationErrorCode.unknown => SnackBarAction(
          label: 'Coba lagi',
          onPressed: () => startTripWithFeedback(context, location),
        ),
        LocationErrorCode.permissionDenied => null,
      },
    ),
  );
}

Future<bool> _confirmReplace(BuildContext context, String currentName) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Ganti rute?'),
      content: Text('Rute ke $currentName akan dihentikan.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Ganti'),
        ),
      ],
    ),
  );

  return result ?? false;
}

class TripRoutePanel extends StatelessWidget {
  const TripRoutePanel({
    super.key,
    required this.location,
    required this.isOpenHere,
    this.openElsewhereName,
  });

  final Location location;

  final bool isOpenHere;

  final String? openElsewhereName;

  @override
  Widget build(BuildContext context) {

    if (isOpenHere) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final trip = watchTrip(context);

    Widget hint(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(text, style: textTheme.bodySmall),
    );

    final List<Widget> children;
    if (!location.hasCoordinate) {
      children = [
        const _RouteButton(onPressed: null),
        hint('Tandai koordinat lewat GPS agar rute bisa dibuka.'),
      ];
    } else if (openElsewhereName != null) {

      children = [
        const _RouteButton(onPressed: null),
        hint('Tutup lapak di $openElsewhereName dulu.'),
      ];
    } else if (trip == null) {
      children = [const _RouteButton(onPressed: null)];
    } else if (trip.isTargetOf(location.id)) {
      children = switch (trip.status) {
        TripStatus.starting => [const _RouteButton.loading()],
        TripStatus.arrived => [
          const TripArrivedMessage(
            text:
                'Kamu sudah tiba. Tekan Buka lapak di sini untuk mulai '
                'berjualan.',
          ),
          const SizedBox(height: AppSpacing.sm),
          _WideOutlinedButton(label: 'Selesai', onPressed: trip.stop),
        ],
        _ => [
          TripSummaryRow(trip: trip),
          const SizedBox(height: AppSpacing.sm),
          _WideOutlinedButton(
            label: 'Hentikan rute',
            icon: Icons.close,
            onPressed: trip.stop,
          ),
        ],
      };
    } else {
      children = [
        _RouteButton(onPressed: () => startTripWithFeedback(context, location)),
      ];
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class TripSummaryRow extends StatelessWidget {
  const TripSummaryRow({super.key, required this.trip});
  final TripViewModel trip;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isStraight = trip.route?.isStraightLine ?? false;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.two_wheeler, size: 18, color: colorScheme.primary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tripSummaryText(trip), style: textTheme.bodyMedium),
              if (isStraight)
                Text(
                  'Rute jalan tidak dapat dimuat. Periksa koneksi internet.',
                  style: textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class TripArrivedMessage extends StatelessWidget {
  const TripArrivedMessage({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check_circle, size: 18, color: AppColors.success),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

class _RouteButton extends StatelessWidget {
  const _RouteButton({required this.onPressed}) : isLoading = false;
  const _RouteButton.loading() : onPressed = null, isLoading = true;

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: isLoading
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.directions, size: 18),
      label: Text(isLoading ? 'Menghitung rute…' : 'Rute ke lokasi'),
    );
  }
}

class _WideOutlinedButton extends StatelessWidget {
  const _WideOutlinedButton({
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return icon == null
        ? OutlinedButton(onPressed: onPressed, child: Text(label))
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
          );
  }
}
