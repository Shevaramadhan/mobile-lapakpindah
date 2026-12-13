import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/active_session_banner.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/location_card.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_times_sheet.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/trip_route_panel.dart';
import 'package:lapakpindah/routes/app_routes.dart';

class LocationListScreen extends StatefulWidget {
  const LocationListScreen({super.key, this.isActive = true});

  final bool isActive;

  @override
  State<LocationListScreen> createState() => _LocationListScreenState();
}

class _LocationListScreenState extends State<LocationListScreen> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LocationViewModel>().loadLocations();
      context.read<SessionViewModel>().loadSessions();
    });
  }

  @override
  void didUpdateWidget(LocationListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isActive && !oldWidget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<SessionViewModel>().loadSessions(),
      );
    }
  }

  void _openDetail(Location location) {
    Navigator.pushNamed(context, AppRoutes.locationDetail, arguments: location);
  }

  Future<void> _closeActive(String locationName) async {
    final active = context.read<SessionViewModel>().activeSession;
    if (active == null) return;
    final closed = await showCloseSessionSheet(
      context,
      session: active,
      locationName: locationName,
    );
    if (closed == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lapak ditutup. Sesi jualan selesai.')),
    );
  }

  Future<void> _openAddForm() async {

    context.read<LocationViewModel>().clearSaveError();

    final result = await Navigator.pushNamed(context, AppRoutes.locationForm);

    if (!mounted) return;

    if (result is Location) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lokasi "${result.name}" ditambahkan')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Lokasi'),
        actions: [
          IconButton(
            tooltip: 'Riwayat sesi',
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.sessionHistory),
            icon: const Icon(Icons.history),
          ),
        ],
      ),

      body: Consumer<LocationViewModel>(
        builder: (context, vm, _) {
          return switch (vm.status) {
            ViewStatus.loading => const LoadingView(
              message: 'Memuat lokasi...',
            ),
            ViewStatus.error => ErrorView(
              message: vm.errorMessage,
              onRetry: vm.loadLocations,
            ),
            ViewStatus.success =>
              vm.locations.isEmpty

                  ? const EmptyView(
                      message: 'Belum ada lokasi.\nTekan + untuk menambah lokasi jualan.',
                      icon: Icons.location_off_outlined,
                    )
                  : _buildList(vm),
          };
        },
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-lokasi',
        tooltip: 'Tambah lokasi',
        onPressed: _openAddForm,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildList(LocationViewModel locationVm) {
    final locations = locationVm.locations;

    final sessionVm = context.watch<SessionViewModel>();
    final active = sessionVm.activeSession;

    final trip = watchTrip(context);
    final now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            0,
          ),
          child: ActiveSessionBanner(
            session: active,
            locationName: active == null
                ? ''
                : locationVm.nameOf(active.locationId),
            onClose: () => _closeActive(locationVm.nameOf(active!.locationId)),
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Text(
            'Lokasi tersimpan (${locations.length})',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),

        Expanded(
          child: ListView.separated(

            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              88,
            ),
            itemCount: locations.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final location = locations[index];
              final count = sessionVm.sessionsAt(location.id).length;
              final last = sessionVm.lastSessionAt(location.id);
              return LocationCard(
                location: location,

                sessionSummary: last == null
                    ? '$count sesi'
                    : '$count sesi · ${formatLastSession(last.openTime, now)}',
                isOpen: sessionVm.isOpenAt(location.id),
                isHeadingHere: trip?.isHeadingTo(location.id) ?? false,
                onTap: () => _openDetail(location),
              );
            },
          ),
        ),
      ],
    );
  }
}
