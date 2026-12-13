import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/custom_button.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/time_field.dart';
import 'package:lapakpindah/routes/app_routes.dart';

Future<SalesSession?> showOpenSessionSheet(
  BuildContext context,
  Location location,
) {
  context.read<SessionViewModel>().clearSaveError();
  return showModalBottomSheet<SalesSession>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _OpenSessionSheet(location: location),
  );
}

class _OpenSessionSheet extends StatefulWidget {
  const _OpenSessionSheet({required this.location});
  final Location location;

  @override
  State<_OpenSessionSheet> createState() => _OpenSessionSheetState();
}

class _OpenSessionSheetState extends State<_OpenSessionSheet> {

  final DateTime _openTime = DateTime.now();

  late DateTime _plannedClose = _openTime.add(const Duration(hours: 4));

  Future<void> _pickPlannedClose() async {
    final picked = await pickTime24h(
      context,
      initialTime: TimeOfDay.fromDateTime(_plannedClose),
      helpText: 'Rencana jam tutup',
    );
    if (picked == null) return;

    var close = withClock(_openTime, picked.hour, picked.minute);

    if (!close.isAfter(_openTime)) close = close.add(const Duration(days: 1));
    setState(() => _plannedClose = close);
  }

  Future<void> _markCoordinate(Location current) async {

    await Navigator.pushNamed(
      context,
      AppRoutes.locationForm,
      arguments: current,
    );
  }

  Future<void> _start(Location current) async {
    final session = await context.read<SessionViewModel>().openSession(
      current,
      _plannedClose,
    );
    if (!mounted) return;

    if (session != null) Navigator.pop(context, session);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final current =
        context.watch<LocationViewModel>().findById(widget.location.id) ??
        widget.location;
    final needsCoordinate = !current.hasCoordinate;

    return Consumer<SessionViewModel>(
      builder: (context, vm, _) {
        return SingleChildScrollView(
          child: Padding(

            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Buka lapak', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(current.name, style: textTheme.titleSmall),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                Row(
                  children: [
                    Expanded(
                      child: TimeField(
                        label: 'Jam buka (otomatis)',
                        value: formatClock(_openTime),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TimeField(
                        label: 'Rencana jam tutup',
                        value: formatClock(_plannedClose),
                        onTap: vm.isSaving ? null : _pickPlannedClose,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusCard,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_none,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Jam buka dicatat otomatis. Tutup lapak sekitar pukul '
                          '${formatClock(_plannedClose)}.',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),

                if (needsCoordinate) ...[
                  const SizedBox(height: AppSpacing.md),
                  _NeedsCoordinateBox(
                    onMark: vm.isSaving ? null : () => _markCoordinate(current),
                  ),
                ],

                if (vm.saveError != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  ErrorBanner(message: vm.saveError!),
                ],
                const SizedBox(height: AppSpacing.lg),

                LapakPrimaryButton(
                  label: 'Mulai jualan',
                  isLoading: vm.isSaving,

                  onPressed: needsCoordinate ? null : () => _start(current),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NeedsCoordinateBox extends StatelessWidget {
  const _NeedsCoordinateBox({required this.onMark});

  final VoidCallback? onMark;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(

        color: AppColors.warningContainer,
        borderRadius: BorderRadius.circular(AppSpacing.borderRadiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_off_outlined,
                size: 20,
                color: colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Koordinat lokasi belum ditandai. Tandai dulu lewat GPS '
                  'sebelum membuka lapak, agar Rute ke lokasi bisa dipakai.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: onMark,
            icon: const Icon(Icons.my_location, size: 18),
            label: const Text('Tandai koordinat'),
          ),
        ],
      ),
    );
  }
}
