import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/home/views/widgets/dashboard_card.dart';

class ModuleGrid extends StatelessWidget {
  const ModuleGrid({super.key, required this.onNavigateToTab});

  final void Function(int index)? onNavigateToTab;

  static const List<_ModuleItem> _modules = [
    _ModuleItem(
      title: 'Lokasi & Sesi',
      subtitle: 'Tempat jualan & buka lapak',
      icon: Icons.location_on_outlined,
      tabIndex: 1,
    ),
    _ModuleItem(
      title: 'Pengeluaran',
      subtitle: 'Catat biaya & foto nota',
      icon: Icons.receipt_long_outlined,
      tabIndex: 2,
    ),
    _ModuleItem(
      title: 'Penjualan',
      subtitle: 'Catat produk terjual',
      icon: Icons.shopping_bag_outlined,
      tabIndex: 3,
    ),
    _ModuleItem(
      title: 'Evaluasi Lokasi',
      subtitle: 'Peringkat & tren laba',
      icon: Icons.bar_chart,
      tabIndex: 4,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics:
          const NeverScrollableScrollPhysics(),
      itemCount: _modules.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,

        mainAxisExtent: 94,
      ),
      itemBuilder: (context, index) {
        final module = _modules[index];
        return _ModuleCard(
          item: module,
          onTap: () => onNavigateToTab?.call(module.tabIndex),
        );
      },
    );
  }
}

class _ModuleItem {
  final String title;
  final String subtitle;
  final IconData icon;

  final int tabIndex;

  const _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tabIndex,
  });
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.item, required this.onTap});

  final _ModuleItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {

    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return DashboardCard(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.borderRadius,
                    ),
                  ),
                  child: Icon(
                    item.icon,
                    color: colorScheme.onPrimaryContainer,
                    size: 18,
                  ),
                ),

                const Spacer(),

                Text(
                  item.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontSize: 14,
                    height: 18 / 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.subtitle,
                  style: textTheme.labelMedium,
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
