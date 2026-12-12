import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_tile.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_times_sheet.dart';

/// Halaman pendukung Riwayat Sesi (Figma M1·6): semua sesi yang pernah
/// dilakukan, bisa difilter tanggal & lokasi, dan jamnya bisa dikoreksi.
class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key, this.locationId});

  /// Filter lokasi awal (dari "Lihat semua" di Detail Lokasi). null = semua.
  final String? locationId;

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  // ── State filter (hanya milik layar ini, cukup setState) ──
  late String? _locationId = widget.locationId;
  DateTimeRange? _range; // null = semua tanggal

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<SessionViewModel>().loadSessions(),
    );
  }

  /// Sesi yang lolos filter lokasi & rentang tanggal.
  List<SalesSession> _filter(List<SalesSession> sessions) {
    return sessions.where((s) {
      if (_locationId != null && s.locationId != _locationId) return false;
      final range = _range;
      if (range == null) return true;
      final day = DateUtils.dateOnly(s.openTime);
      return !day.isBefore(range.start) && !day.isAfter(range.end);
    }).toList();
  }

  // ── Event: tombol filter tanggal ──
  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _range,
      helpText: 'Pilih rentang tanggal',
    );
    if (picked != null) setState(() => _range = picked);
  }

  // ── Event: pensil ditekan → lembar koreksi jam ──
  Future<void> _edit(SalesSession session, String locationName) async {
    final saved = await showEditSessionSheet(
      context,
      session: session,
      locationName: locationName,
    );
    if (saved == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Jam sesi diperbarui')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final locationVm = context.watch<LocationViewModel>();
    final range = _range;

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Sesi')),
      body: Consumer<SessionViewModel>(
        builder: (context, vm, _) {
          if (vm.status == ViewStatus.loading) {
            return const LoadingView(message: 'Memuat riwayat sesi...');
          }
          if (vm.status == ViewStatus.error) {
            return ErrorView(
              message: vm.errorMessage,
              onRetry: vm.loadSessions,
            );
          }

          final sessions = _filter(vm.sessions);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              // ── Filter: tanggal & lokasi ──
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickRange,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        range == null
                            ? 'Semua tanggal'
                            : '${formatShortDay(range.start)} – '
                                  '${formatShortDay(range.end)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (range != null)
                    IconButton(
                      tooltip: 'Hapus filter tanggal',
                      onPressed: () => setState(() => _range = null),
                      icon: const Icon(Icons.close),
                    ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      initialValue: _locationId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Semua lokasi'),
                        ),
                        for (final location in locationVm.locations)
                          DropdownMenuItem(
                            value: location.id,
                            child: Text(
                              location.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => _locationId = value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '${sessions.length} sesi ditemukan',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.sm),

              if (sessions.isEmpty)
                const EmptyView(
                  message: 'Belum ada sesi yang cocok dengan filter.',
                  icon: Icons.history,
                )
              else
                for (final session in sessions) ...[
                  SessionTile(
                    session: session,
                    locationName: locationVm.nameOf(session.locationId),
                    onEdit: () =>
                        _edit(session, locationVm.nameOf(session.locationId)),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          );
        },
      ),
    );
  }
}
