import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/home/views/widgets/dashboard_card.dart';

/// Grid 2×2 kartu modul yang membuka tab masing-masing.
class ModuleGrid extends StatelessWidget {
  const ModuleGrid({super.key, required this.onNavigateToTab});

  /// Dipanggil dengan index tab tujuan saat kartu diketuk.
  final void Function(int index)? onNavigateToTab;

  // Data kartu modul (list berisi objek _ModuleItem)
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
      shrinkWrap: true, // tinggi grid mengikuti isi (berada di dalam ListView)
      physics:
          const NeverScrollableScrollPhysics(), // scroll ikut ListView induk
      itemCount: _modules.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        // Tinggi tetap 94px aman dari overflow di HP sempit (360px) & tidak melar di tablet.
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

/// Data satu kartu modul (M2: class + constructor).
class _ModuleItem {
  final String title;
  final String subtitle;
  final IconData icon;

  /// Index tab tujuan di bottom navigation.
  final int tabIndex;

  const _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tabIndex,
  });
}

/// Satu kartu modul: ikon dalam kotak, judul, keterangan.
class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.item, required this.onTap});

  final _ModuleItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Gaya teks & warna dari tema (app_theme.dart)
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
                // Ikon dalam kotak oranye muda sesuai Figma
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
                // Spacer: dorong judul ke bawah kartu (tinggi kartu tetap dari GridView)
                const Spacer(),
                // maxLines 1: judul tidak turun 2 baris → tidak overflow.
                // Figma: judul kartu modul 14 Bold → titleSmall diperkecil.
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
