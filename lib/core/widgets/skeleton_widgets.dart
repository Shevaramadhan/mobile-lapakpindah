import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Menyediakan nilai denyut shimmer (0.0 -> 1.0) dari satu [AnimationController]
/// untuk seluruh [SkeletonBox] di bawahnya agar hemat memori & 60fps tanpa package luar.
class ShimmerScope extends StatefulWidget {
  const ShimmerScope({super.key, required this.child});

  final Widget child;

  @override
  State<ShimmerScope> createState() => _ShimmerScopeState();
}

class _ShimmerScopeState extends State<ShimmerScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return _ShimmerData(progress: 0.5, child: widget.child);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          _ShimmerData(progress: _controller.value, child: child!),
      child: widget.child,
    );
  }
}

class _ShimmerData extends InheritedWidget {
  const _ShimmerData({required this.progress, required super.child});

  final double progress;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerData>()?.progress ??
      0.5;

  @override
  bool updateShouldNotify(_ShimmerData oldWidget) =>
      oldWidget.progress != progress;
}

/// Blok wireframe berkilau (shimmer) untuk placeholder teks, gambar, atau tombol.
///
/// Bisa dipakai langsung oleh semua modul (Modul 1–4) di dalam [ShimmerScope].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppSpacing.borderRadius,
    this.isCircle = false,
  });

  final double? width;
  final double height;
  final double borderRadius;
  final bool isCircle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final progress = _ShimmerData.of(context);
    // Geser highlight gradasi melintasi kotak dari kiri (-1.6) ke kanan (+1.6).
    final slide = -1.6 + (progress * 3.2);
    final base = colorScheme.surfaceContainer;
    final highlight = Color.lerp(
      colorScheme.surface,
      colorScheme.outlineVariant,
      0.22,
    )!;

    return Container(
      width: isCircle ? height : width,
      height: height,
      decoration: BoxDecoration(
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment(slide - 0.8, -0.2),
          end: Alignment(slide + 0.8, 0.2),
          colors: [base, highlight, base],
          stops: const [0.1, 0.5, 0.9],
        ),
      ),
    );
  }
}

/// Pembungkus kartu wireframe seragam mengikuti tema kartu global.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Wireframe loading daftar kartu umum (dipakai default oleh [LoadingView] untuk
/// Modul 1 Lokasi, Modul 2 Pengeluaran, dan daftar lainnya).
class SkeletonListView extends StatelessWidget {
  const SkeletonListView({super.key, this.itemCount = 4, this.message});

  final int itemCount;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return ShimmerScope(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (message != null && message!.trim().isNotEmpty) ...[
                  Row(
                    children: [
                      const SkeletonBox(height: 16, width: 16, isCircle: true),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          message!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                for (var i = 0; i < itemCount; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.md),
                  SkeletonCard(
                    child: Row(
                      children: [
                        const SkeletonBox(
                          width: 42,
                          height: 42,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SkeletonBox(
                                width: i.isEven ? 160 : 130,
                                height: 14,
                                borderRadius: 6,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              SkeletonBox(
                                width: i.isEven ? 210 : 180,
                                height: 11,
                                borderRadius: 6,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const SkeletonBox(
                          width: 56,
                          height: 22,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wireframe khusus layar Beranda (header sapaan, kartu peta sesi, estimasi bersih, grid 2x2).
class HomeSkeletonView extends StatelessWidget {
  const HomeSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header sapaan + chip status sesi
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 110, height: 12, borderRadius: 6),
                        SizedBox(height: 6),
                        SkeletonBox(width: 185, height: 22, borderRadius: 6),
                      ],
                    ),
                    SkeletonBox(
                      width: 96,
                      height: 28,
                      borderRadius: AppSpacing.borderRadius,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Kartu peta sesi aktif (tinggi 120px selaras dengan ActiveSessionCard)
                const SkeletonCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SkeletonBox(height: 120, borderRadius: 0),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SkeletonBox(
                                    width: 140,
                                    height: 15,
                                    borderRadius: 6,
                                  ),
                                  SizedBox(height: 6),
                                  SkeletonBox(
                                    width: 180,
                                    height: 11,
                                    borderRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: AppSpacing.sm),
                            SkeletonBox(
                              width: 90,
                              height: 36,
                              borderRadius: AppSpacing.borderRadius,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Kartu Estimasi Bersih
                const SkeletonCard(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SkeletonBox(width: 150, height: 13, borderRadius: 6),
                          SkeletonBox(width: 106, height: 20, borderRadius: 4),
                        ],
                      ),
                      SizedBox(height: AppSpacing.sm),
                      SkeletonBox(width: 180, height: 28, borderRadius: 6),
                      SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SkeletonBox(
                                  width: 72,
                                  height: 11,
                                  borderRadius: 6,
                                ),
                                SizedBox(height: 5),
                                SkeletonBox(
                                  width: 104,
                                  height: 15,
                                  borderRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: AppSpacing.lg),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SkeletonBox(
                                  width: 82,
                                  height: 11,
                                  borderRadius: 6,
                                ),
                                SizedBox(height: 5),
                                SkeletonBox(
                                  width: 104,
                                  height: 15,
                                  borderRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Grid 2x2 modul (selaras dengan childAspectRatio 1.95)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 1.95,
                  children: const [
                    _ModuleSkeletonTile(),
                    _ModuleSkeletonTile(),
                    _ModuleSkeletonTile(),
                    _ModuleSkeletonTile(),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModuleSkeletonTile extends StatelessWidget {
  const _ModuleSkeletonTile();

  @override
  Widget build(BuildContext context) {
    return const SkeletonCard(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 32, height: 32, borderRadius: 6),
          Spacer(),
          SkeletonBox(width: 96, height: 13, borderRadius: 6),
          SizedBox(height: 5),
          SkeletonBox(width: 118, height: 10, borderRadius: 6),
        ],
      ),
    );
  }
}

/// Wireframe khusus layar Evaluasi Lokasi (peringkat 3 baris, grafik tren, progres target).
class EvaluationSkeletonView extends StatelessWidget {
  const EvaluationSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SkeletonBox(width: 110, height: 12, borderRadius: 6),
            const SizedBox(height: 6),
            const SkeletonBox(width: 170, height: 22, borderRadius: 8),
            const SizedBox(height: AppSpacing.md),

            // Kartu peringkat lokasi
            SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 120, height: 14, borderRadius: 6),
                      SkeletonBox(width: 84, height: 10, borderRadius: 6),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.md),
                    const Row(
                      children: [
                        SkeletonBox(width: 32, height: 32, borderRadius: 10),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SkeletonBox(
                                width: 135,
                                height: 14,
                                borderRadius: 6,
                              ),
                              SizedBox(height: 6),
                              SkeletonBox(
                                width: 64,
                                height: 10,
                                borderRadius: 6,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            SkeletonBox(width: 70, height: 14, borderRadius: 6),
                            SizedBox(height: 6),
                            SkeletonBox(width: 52, height: 9, borderRadius: 6),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Kartu grafik tren laba
            const SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 90, height: 14, borderRadius: 6),
                          SizedBox(height: 6),
                          SkeletonBox(width: 110, height: 10, borderRadius: 6),
                        ],
                      ),
                      SkeletonBox(width: 92, height: 30, borderRadius: 10),
                    ],
                  ),
                  SizedBox(height: AppSpacing.lg),
                  SkeletonBox(height: 168, borderRadius: 12),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Kartu target laba
            const SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 140, height: 14, borderRadius: 6),
                      SkeletonBox(
                        width: 72,
                        height: 20,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.md),
                  SkeletonBox(width: 160, height: 24, borderRadius: 8),
                  SizedBox(height: AppSpacing.md),
                  SkeletonBox(
                    height: 10,
                    borderRadius: AppSpacing.borderRadiusPill,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wireframe khusus halaman form (seperti Form Kelola Target Laba).
class FormSkeletonView extends StatelessWidget {
  const FormSkeletonView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (message != null && message!.trim().isNotEmpty) ...[
              Text(message!, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: AppSpacing.md),
            ],
            const SkeletonBox(width: 96, height: 13, borderRadius: 6),
            const SizedBox(height: 8),
            const SkeletonBox(height: 48, borderRadius: 10),
            const SizedBox(height: AppSpacing.lg),
            const SkeletonBox(width: 160, height: 13, borderRadius: 6),
            const SizedBox(height: 8),
            const SkeletonBox(height: 52, borderRadius: 10),
            const SizedBox(height: AppSpacing.lg),
            const Row(
              children: [
                Expanded(child: SkeletonBox(height: 40, borderRadius: 10)),
                SizedBox(width: AppSpacing.xs),
                Expanded(child: SkeletonBox(height: 40, borderRadius: 10)),
                SizedBox(width: AppSpacing.xs),
                Expanded(child: SkeletonBox(height: 40, borderRadius: 10)),
                SizedBox(width: AppSpacing.xs),
                Expanded(child: SkeletonBox(height: 40, borderRadius: 10)),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            const SkeletonBox(height: 52, borderRadius: 10),
          ],
        ),
      ),
    );
  }
}
