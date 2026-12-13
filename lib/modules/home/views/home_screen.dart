import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/core/widgets/notification_bell_button.dart';
import 'package:lapakpindah/core/widgets/profile_sheet.dart';
import 'package:lapakpindah/core/widgets/skeleton_widgets.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/home/views/widgets/greeting_header.dart';
import 'package:lapakpindah/modules/home/views/widgets/module_grid.dart';
import 'package:lapakpindah/modules/home/views/widgets/net_estimate_card.dart';
import 'package:lapakpindah/modules/home/views/widgets/session_card.dart';
import 'package:lapakpindah/modules/home/views/widgets/trip_card.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/session_times_sheet.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/trip_route_panel.dart';
import 'package:lapakpindah/routes/app_routes.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onNavigateToTab, this.isActive = true});

  final void Function(int index)? onNavigateToTab;

  final bool isActive;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboard());
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isActive && !oldWidget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboard());
    }
  }

  Future<void> _loadDashboard() {
    return context.read<HomeViewModel>().loadDashboard();
  }

  Future<void> _closeSession(String locationName) async {
    final session = context.read<HomeViewModel>().activeSession;
    if (session == null) return;
    final closed = await showCloseSessionSheet(
      context,
      session: session,
      locationName: locationName,
    );
    if (closed == null || !mounted) return;

    await _loadDashboard();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lapak ditutup. Sesi jualan selesai.')),
    );
  }

  Future<void> _openTripLocation(Location location) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.locationDetail,
      arguments: location,
    );
    if (!mounted) return;
    await _loadDashboard();
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: _buildAppBar(),
      body: Consumer<HomeViewModel>(
        builder: (context, vm, _) {

          return switch (vm.status) {
            ViewStatus.loading => const HomeSkeletonView(),
            ViewStatus.error => ErrorView(
              message: vm.errorMessage,
              onRetry: _loadDashboard,
            ),
            ViewStatus.success => _buildContent(vm.summary),
          };
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final colorScheme = Theme.of(context).colorScheme;

    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: AppSpacing.lg,
      title: Row(
        children: [
          Icon(
            Icons.storefront,
            color: colorScheme.onPrimaryContainer,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Flexible(
            child: Text('LapakPindah', overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      actions: const [
        NotificationBellButton(size: 40),
        SizedBox(width: AppSpacing.xs),
        ProfileAvatarButton(size: 40),
      ],
    );
  }

  Widget _buildContent(DashboardSummary summary) {

    final userName = context.watch<AuthViewModel>().userName ?? 'Pengguna';

    final trip = watchTrip(context);
    final tripTarget = trip != null && trip.isActive ? trip.target : null;

    return LayoutBuilder(
      builder: (context, constraints) {

        final mapHeight = (constraints.maxHeight - 590).clamp(124.0, 220.0);

        final tripMapHeight = (constraints.maxHeight - 470).clamp(124.0, 400.0);

        return RefreshIndicator(

          onRefresh: _loadDashboard,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 10,
                ),
                children: [
                  GreetingHeader(
                    userName: userName,
                    isSessionActive: summary.isSessionActive,
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  if (summary.isSessionActive)
                    ActiveSessionCard(
                      summary: summary,
                      mapHeight: mapHeight,
                      onClose: () =>
                          _closeSession(summary.locationName ?? 'lokasi ini'),
                    )
                  else if (tripTarget != null)
                    TripCard(
                      trip: trip!,
                      mapHeight: tripMapHeight,
                      onOpenLocation: () => _openTripLocation(tripTarget),
                    )
                  else
                    ClosedSessionCard(
                      onOpen: () => widget.onNavigateToTab?.call(1),
                    ),

                  if (summary.isSessionActive) ...[
                    const SizedBox(height: AppSpacing.sm),
                    NetEstimateCard(summary: summary),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  ModuleGrid(onNavigateToTab: widget.onNavigateToTab),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
