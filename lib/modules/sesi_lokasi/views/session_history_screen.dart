import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/date_range_picker.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_tile.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_times_sheet.dart';

/// Halaman pendukung Riwayat Sesi (Figma M1·6): semua sesi yang pernah
/// dilakukan, bisa difilter tanggal & lokasi, dan jamnya bisa dikoreksi.
class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key, this.locationId});

  /// Filter lokasi awal (opsional). null = semua lokasi.
  final String? locationId;

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  // ── State filter (hanya milik layar ini, cukup setState) ──
  late String? _locationId = widget.locationId;
  DateTimeRange? _range; // null = semua tanggal

  bool get _hasFilter => _locationId != null || _range != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<SessionViewModel>().loadSessions(),
    );
  }

  /// Sesi yang lolos filter lokasi & rentang tanggal.
  List<SalesSession> _filter(List<SalesSession> sessions) {
    final range = _range;
    return sessions.where((s) {
      if (_locationId != null && s.locationId != _locationId) return false;
      if (range == null) return true;
      final day = DateUtils.dateOnly(s.openTime);
      return !day.isBefore(range.start) && !day.isAfter(range.end);
    }).toList();
  }

  // ── Event: tombol filter tanggal → kalender rentang (bahasa Indonesia) ──
  Future<void> _pickRange() async {
    final picked = await pickDateRange(context, initialRange: _range);
    if (picked == null || !mounted) return;
    setState(() => _range = picked);
  }

  // ── Event: tombol filter lokasi → lembar pilihan ──
  Future<void> _pickLocation() async {
    final locations = context.read<LocationViewModel>().locations;
    // Indeks 0 = "Semua lokasi", indeks 1.. = lokasi tersimpan
    final ids = <String?>[null, for (final l in locations) l.id];
    final index = await _showChoiceSheet(
      context,
      title: 'Tampilkan sesi di',
      labels: ['Semua lokasi', for (final l in locations) l.name],
      selectedIndex: ids.indexOf(_locationId).clamp(0, ids.length - 1),
    );
    if (index == null || !mounted) return;
    setState(() => _locationId = ids[index]);
  }

  void _clearFilters() => setState(() {
    _locationId = null;
    _range = null;
  });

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
    final locationId = _locationId;
    final range = _range;

    return Scaffold(
      // Layar tanpa isian ketik: tidak perlu menyusut saat keyboard muncul
      // (misal saat koreksi jam), agar animasi keyboard tetap ringan.
      resizeToAvoidBottomInset: false,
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
              // ── Filter: dua tombol berukuran & bergaya sama ──
              Row(
                children: [
                  Expanded(
                    child: _FilterButton(
                      icon: Icons.calendar_today_outlined,
                      label: range == null
                          ? 'Semua tanggal'
                          : _rangeLabel(range),
                      isActive: range != null,
                      onTap: _pickRange,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _FilterButton(
                      icon: Icons.location_on_outlined,
                      label: locationId == null
                          ? 'Semua lokasi'
                          : locationVm.nameOf(locationId),
                      isActive: locationId != null,
                      onTap: _pickLocation,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Jumlah hasil + hapus filter ──
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${sessions.length} sesi ditemukan',
                      style: textTheme.labelLarge,
                    ),
                  ),
                  if (_hasFilter)
                    TextButton(
                      onPressed: _clearFilters,
                      child: const Text('Hapus filter'),
                    ),
                ],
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

/// "2 Des – 11 Des", atau "12 Des" jika rentang hanya satu hari.
String _rangeLabel(DateTimeRange range) =>
    DateUtils.isSameDay(range.start, range.end)
    ? formatShortDay(range.start)
    : '${formatShortDay(range.start)} – ${formatShortDay(range.end)}';

/// Tombol filter: ikon + teks pilihan saat ini + panah bawah.
/// Berlatar oranye muda saat filter sedang dipakai (bukan "Semua").
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppSpacing.borderRadius);
    final foreground = colorScheme.onPrimaryContainer;

    return Material(
      color: isActive ? colorScheme.primaryContainer : colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colorScheme.primary),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          height: 48, // area sentuh minimal (NFR-03)
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(color: foreground),
                  ),
                ),
                Icon(Icons.expand_more, size: 20, color: foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lembar bawah berisi daftar pilihan; pilihan aktif diberi tanda centang.
/// Hasil: indeks pilihan, atau null jika lembar ditutup tanpa memilih.
Future<int?> _showChoiceSheet(
  BuildContext context, {
  required String title,
  required List<String> labels,
  required int selectedIndex,
}) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true, // daftar lokasi panjang tetap bisa digulir
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      final colorScheme = Theme.of(context).colorScheme;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(title, style: textTheme.titleMedium),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      ListTile(
                        title: Text(
                          labels[i],
                          style: textTheme.bodyLarge?.copyWith(
                            color: i == selectedIndex
                                ? colorScheme.onPrimaryContainer
                                : null,
                          ),
                        ),
                        trailing: i == selectedIndex
                            ? Icon(
                                Icons.check,
                                color: colorScheme.onPrimaryContainer,
                              )
                            : null,
                        onTap: () => Navigator.pop(context, i),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
