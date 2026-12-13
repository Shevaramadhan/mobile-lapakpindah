import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/services/fcm_service.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/views/home_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_list_screen.dart';
import 'package:lapakpindah/modules/pengeluaran/views/pengeluaran_screen.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/modules/penjualan/views/sale_screen.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/evaluation_screen.dart';
import 'package:lapakpindah/routes/app_routes.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  static const double railBreakpoint = 840;
  static const double extendedRailBreakpoint = 1024;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {

  static const _tabs = [
    _NavItemData(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    _NavItemData(
      icon: Icons.location_on_outlined,
      activeIcon: Icons.location_on_rounded,
      label: 'Lokasi',
    ),
    _NavItemData(
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      label: 'Biaya',
    ),
    _NavItemData(
      icon: Icons.shopping_bag_outlined,
      activeIcon: Icons.shopping_bag_rounded,
      label: 'Penjualan',
    ),
    _NavItemData(
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
      label: 'Evaluasi',
    ),
  ];

  final _tabsKey = GlobalKey();

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    fcmService.requestedTab.addListener(_onFcmTabRequested);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      fcmService.markHomeReady();
      _ensureSessionRestored();
    });
  }

  Future<void> _ensureSessionRestored() async {
    AuthViewModel? auth;
    try {
      auth = context.read<AuthViewModel>();
    } on ProviderNotFoundException {
      return;
    }
    if (auth.isLoggedIn) return;
    final restored = await auth.checkSavedSession();
    if (!mounted) return;

    if (!restored && ApiClient.shared != null) {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
    }
  }

  @override
  void dispose() {
    fcmService.requestedTab.removeListener(_onFcmTabRequested);
    fcmService.markHomeClosed();
    super.dispose();
  }

  void _onFcmTabRequested() {
    final targetTab = fcmService.requestedTab.value;
    if (targetTab == null || targetTab < 0 || targetTab >= _tabs.length) return;
    if (mounted) {
      setState(() => _currentIndex = targetTab);
    }
    fcmService.clearRequestedTab();
  }

  void _onTabSelected(int index) {
    final previous = _currentIndex;
    setState(() => _currentIndex = index);
    if (index == 3 && previous != 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          context.read<SaleViewModel>().refreshSessionData();
        } on ProviderNotFoundException {
          return;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {

    final tabContent = IndexedStack(
      key: _tabsKey,
      index: _currentIndex,
      children: [

        HomeScreen(
          onNavigateToTab: _onTabSelected,
          isActive: _currentIndex == 0,
        ),
        LocationListScreen(
          isActive: _currentIndex == 1,
        ),
        PengeluaranScreen(
          onNavigateToLocationTab: () => _onTabSelected(1),
          isActive: _currentIndex == 2,
        ),
        const SaleScreen(),
        EvaluationScreen(isActive: _currentIndex == 4),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail =
            constraints.maxWidth >= MainNavigationScreen.railBreakpoint;
        final extended =
            constraints.maxWidth >= MainNavigationScreen.extendedRailBreakpoint;
        final colorScheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        return Scaffold(
          body: Row(
            children: [
              if (useRail) ...[
                NavigationRail(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _onTabSelected,
                  extended: extended,
                  labelType: extended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  backgroundColor: colorScheme.surface,
                  indicatorColor: colorScheme.primaryContainer,
                  selectedIconTheme: IconThemeData(
                    color: colorScheme.onPrimaryContainer,
                  ),
                  unselectedIconTheme: IconThemeData(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  selectedLabelTextStyle: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                  ),
                  unselectedLabelTextStyle: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  destinations: [
                    for (final tab in _tabs)
                      NavigationRailDestination(
                        icon: Icon(tab.icon),
                        selectedIcon: Icon(tab.activeIcon),
                        label: Text(tab.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(child: tabContent),
            ],
          ),
          bottomNavigationBar: useRail ? null : _buildBottomNavBar(),
        );
      },
    );
  }

  Widget _buildBottomNavBar() {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppSpacing.navBarHeight - 8,
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: _NavItem(
                    data: _tabs[i],
                    isActive: _currentIndex == i,
                    onTap: () => _onTabSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.data,
    required this.isActive,
    required this.onTap,
  });

  final _NavItemData data;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = isActive
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;
    final radius = BorderRadius.circular(AppSpacing.borderRadius);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: isActive ? colorScheme.primary : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(

            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isActive ? data.activeIcon : data.icon,
                  size: 20,
                  color: color,
                ),
                const SizedBox(height: 2),
                Text(
                  data.label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
  final IconData icon;
  final IconData activeIcon;
  final String label;
}
