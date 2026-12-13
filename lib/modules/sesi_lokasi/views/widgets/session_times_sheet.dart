import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/widgets/custom_button.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/time_field.dart';

Future<SalesSession?> showCloseSessionSheet(
  BuildContext context, {
  required SalesSession session,
  required String locationName,
}) {
  context.read<SessionViewModel>().clearSaveError();
  return showModalBottomSheet<SalesSession>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SessionTimesSheet(
      session: session,
      locationName: locationName,
      isClosing: true,
    ),
  );
}

Future<SalesSession?> showEditSessionSheet(
  BuildContext context, {
  required SalesSession session,
  required String locationName,
}) {
  context.read<SessionViewModel>().clearSaveError();
  return showModalBottomSheet<SalesSession>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SessionTimesSheet(
      session: session,
      locationName: locationName,
      isClosing: false,
    ),
  );
}

class _SessionTimesSheet extends StatefulWidget {
  const _SessionTimesSheet({
    required this.session,
    required this.locationName,
    required this.isClosing,
  });

  final SalesSession session;
  final String locationName;
  final bool isClosing;

  @override
  State<_SessionTimesSheet> createState() => _SessionTimesSheetState();
}

class _SessionTimesSheetState extends State<_SessionTimesSheet> {
  late DateTime _openTime = widget.session.openTime;

  late DateTime? _closeTime = widget.isClosing
      ? DateTime.now()
      : widget.session.closeTime;

  Future<DateTime?> _pickTime(DateTime current, String helpText) async {
    final picked = await pickTime24h(
      context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: helpText,
    );
    if (picked == null) return null;
    return withClock(current, picked.hour, picked.minute);
  }

  Future<void> _editOpenTime() async {
    final picked = await _pickTime(_openTime, 'Jam buka');
    if (picked != null) setState(() => _openTime = picked);
  }

  Future<void> _editCloseTime() async {
    var picked = await _pickTime(_closeTime!, 'Jam tutup');
    if (picked == null) return;

    if (!picked.isAfter(_openTime)) {
      picked = withClock(
        _openTime.add(const Duration(days: 1)),
        picked.hour,
        picked.minute,
      );
    }
    setState(() => _closeTime = picked);
  }

  Future<void> _submit() async {
    final vm = context.read<SessionViewModel>();
    final result = widget.isClosing
        ? await vm.closeSession(
            widget.session,
            openTime: _openTime,
            closeTime: _closeTime!,
          )
        : await vm.correctTimes(
            widget.session,
            openTime: _openTime,
            closeTime: _closeTime,
          );
    if (!mounted) return;
    if (result != null) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final closeTime = _closeTime;

    return Consumer<SessionViewModel>(
      builder: (context, vm, _) {
        final canEdit = !vm.isSaving;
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
                Text(
                  widget.isClosing ? 'Tutup lapak' : 'Koreksi jam sesi',
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        widget.locationName,
                        style: textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: colorScheme.outline),
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadiusCard,
                    ),
                  ),
                  child: Column(
                    children: [
                      _TimeRow(
                        label: 'Jam buka',
                        value: formatClock(_openTime),
                        onEdit: canEdit ? _editOpenTime : null,
                      ),
                      if (closeTime != null) ...[
                        const Divider(height: 1),
                        _TimeRow(
                          label: 'Jam tutup',
                          value: formatClock(closeTime),
                          onEdit: canEdit ? _editCloseTime : null,
                        ),
                      ],
                      const Divider(height: 1),
                      _TimeRow(
                        label: 'Lama berjualan',
                        value: formatDuration(
                          (closeTime ?? DateTime.now()).difference(_openTime),
                        ),
                      ),
                    ],
                  ),
                ),

                if (vm.saveError != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  ErrorBanner(message: vm.saveError!),
                ],
                const SizedBox(height: AppSpacing.lg),

                LapakPrimaryButton(
                  label: widget.isClosing ? 'Tutup sesi' : 'Simpan koreksi',
                  isLoading: vm.isSaving,
                  onPressed: _submit,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: canEdit ? () => Navigator.pop(context) : null,
                  child: const Text('Batal'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.label, required this.value, this.onEdit});

  final String label;
  final String value;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            Expanded(child: Text(label, style: textTheme.bodyMedium)),
            Text(value, style: textTheme.titleSmall),
            if (onEdit != null)
              TextButton(onPressed: onEdit, child: const Text('Ubah')),
          ],
        ),
      ),
    );
  }
}
