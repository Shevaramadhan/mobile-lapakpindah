import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/modules/onboarding/models/onboarding_slide_data.dart';

/// Panggung visual hybrid Onboarding: gradien modul, orb kedalaman,
/// chip melayang, ilustrasi vektor UMKM, dan kartu mini-UI beranimasi.
class OnboardingHeroStage extends StatelessWidget {
  const OnboardingHeroStage({
    super.key,
    required this.slide,
    required this.isActive,
  });

  final OnboardingSlideData slide;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stageHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight.clamp(0.0, 356.0)
            : 320.0;
        final compact = stageHeight < 250;

        return Container(
          height: stageHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: slide.stageBorder),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [slide.stageGradTop, slide.stageGradBot],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Stack(
              children: [
                // Aksen lingkaran cahaya latar (depth orbs)
                Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      width: stageHeight * 0.62,
                      height: stageHeight * 0.62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: slide.orbColor.withValues(alpha: 0.10),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 24,
                  left: -34,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: slide.orbColor.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Positioned(
                  top: stageHeight * 0.34,
                  right: -24,
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.58),
                    ),
                  ),
                ),
                // Susunan konten: floating chips + ilustrasi UMKM (fleksibel) + kartu mini-UI
                Padding(
                  padding: EdgeInsets.all(compact ? 10 : 14),
                  child: Column(
                    children: [
                      _buildFloatingChipsRow(compact),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: compact ? 4 : 8,
                          ),
                          child: Center(
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey('svg_${slide.index}_$isActive'),
                              tween: Tween(
                                begin: isActive ? 0.90 : 1.0,
                                end: 1.0,
                              ),
                              duration: const Duration(milliseconds: 520),
                              curve: Curves.easeOutBack,
                              builder: (context, scale, child) =>
                                  Transform.scale(
                                    scale: scale,
                                    child: Opacity(
                                      opacity: scale.clamp(0.0, 1.0),
                                      child: child,
                                    ),
                                  ),
                              child: SvgPicture.asset(
                                slide.svgAsset,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      ),
                      TweenAnimationBuilder<double>(
                        key: ValueKey('card_${slide.index}_$isActive'),
                        tween: Tween(begin: isActive ? 0.0 : 1.0, end: 1.0),
                        duration: const Duration(milliseconds: 560),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, child) => Transform.translate(
                          offset: Offset(0, (1 - t) * 14),
                          child: Opacity(opacity: t, child: child),
                        ),
                        child: _buildLiveMiniCard(context, compact),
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

  Widget _buildFloatingChipsRow(bool compact) {
    final (left, right) = switch (slide.index) {
      0 => (
        _FloatingChip(
          label: 'Sesi aktif',
          leading: Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
            ),
          ),
          textColor: AppColors.textPrimary,
          compact: compact,
        ),
        _FloatingChip(
          label: 'Pengingat 10.30',
          icon: Icons.notifications_active_outlined,
          iconColor: AppColors.primary,
          textColor: AppColors.primaryDark,
          compact: compact,
        ),
      ),
      1 => (
        _FloatingChip(
          label: 'Foto nota aman',
          icon: Icons.photo_camera_outlined,
          iconColor: AppColors.primaryDark,
          textColor: AppColors.textPrimary,
          compact: compact,
        ),
        _FloatingChip(
          label: 'Limit terjaga',
          icon: Icons.warning_amber_rounded,
          iconColor: const Color(0xFFB45309),
          textColor: const Color(0xFFB45309),
          compact: compact,
        ),
      ),
      2 => (
        _FloatingChip(
          label: 'Katalog cepat +1',
          icon: Icons.auto_awesome_rounded,
          iconColor: AppColors.primary,
          textColor: AppColors.primaryDark,
          compact: compact,
        ),
        _FloatingChip(
          label: 'Balik modal!',
          icon: Icons.check_circle_rounded,
          iconColor: AppColors.success,
          textColor: AppColors.success,
          compact: compact,
        ),
      ),
      _ => (
        _FloatingChip(
          label: 'Peringkat #1',
          icon: Icons.auto_awesome_rounded,
          iconColor: const Color(0xFFD97706),
          textColor: AppColors.primaryDark,
          compact: compact,
        ),
        _FloatingChip(
          label: '+24% minggu ini',
          icon: Icons.trending_up_rounded,
          iconColor: AppColors.success,
          textColor: AppColors.success,
          compact: compact,
        ),
      ),
    };

    return TweenAnimationBuilder<double>(
      key: ValueKey('chips_${slide.index}_$isActive'),
      tween: Tween(begin: isActive ? 0.0 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(0, (1 - t) * -8),
        child: Opacity(opacity: t, child: child),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: left),
          const SizedBox(width: 6),
          Flexible(child: right),
        ],
      ),
    );
  }

  Widget _buildLiveMiniCard(BuildContext context, bool compact) {
    return switch (slide.index) {
      0 => _buildSlide1Card(context, compact),
      1 => _buildSlide2Card(context, compact),
      2 => _buildSlide3Card(context, compact),
      _ => _buildSlide4Card(context, compact),
    };
  }

  BoxDecoration _miniCardDecoration({Color? borderColor}) {
    return BoxDecoration(
      color: AppColors.surfaceCard,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: borderColor ?? AppColors.inputBorder.withValues(alpha: 0.6),
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.textPrimary.withValues(alpha: 0.08),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  /// Slide 1: Kartu sesi aktif CFD Jam Gadang + badge GPS.
  Widget _buildSlide1Card(BuildContext context, bool compact) {
    final tt = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 13, vertical: compact ? 8 : 11),
      decoration: _miniCardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'CFD Jam Gadang',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleSmall?.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  'Buka 06.10 · Rencana tutup 10.30',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.my_location_rounded,
                  size: 13,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 4),
                Text(
                  'GPS',
                  style: tt.labelSmall?.copyWith(color: AppColors.primaryDark),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Slide 2: Kartu batas pengeluaran dengan progress bar terisi mulus 0% → 80%.
  Widget _buildSlide2Card(BuildContext context, bool compact) {
    final tt = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 13, vertical: compact ? 8 : 11),
      decoration: _miniCardDecoration(),
      child: TweenAnimationBuilder<double>(
        key: ValueKey('budget_${slide.index}_$isActive'),
        tween: Tween(begin: isActive ? 0.0 : 0.80, end: 0.80),
        duration: const Duration(milliseconds: 680),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            'Rp 160.000',
                            style: tt.titleSmall?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.error,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '/ Rp 200 rb',
                            style: tt.labelMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${(progress * 100).round()}% batas',
                      style: tt.labelSmall?.copyWith(
                        fontSize: 10,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 6 : 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: const Color(0xFFFEE2E2),
                  valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Slide 3: Kartu penjualan hari ini dengan animasi count-up ke Rp 560.000.
  Widget _buildSlide3Card(BuildContext context, bool compact) {
    final tt = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 13, vertical: compact ? 8 : 11),
      decoration: _miniCardDecoration(borderColor: const Color(0xFFB7E4CC)),
      child: TweenAnimationBuilder<double>(
        key: ValueKey('sales_${slide.index}_$isActive'),
        tween: Tween(begin: isActive ? 0.0 : 1.0, end: 1.0),
        duration: const Duration(milliseconds: 680),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) {
          final currentRp = (560 * t).round();
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Penjualan Hari Ini',
                      style: tt.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Rp $currentRp.000',
                      style: tt.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.successContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '+Rp 400 rb',
                      style: tt.labelSmall?.copyWith(color: AppColors.success),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text('28 produk terjual', style: tt.labelMedium),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// Slide 4: Kartu Peringkat #1 CFD Jam Gadang + animasi bar Target 78%.
  Widget _buildSlide4Card(BuildContext context, bool compact) {
    final tt = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 8 : 10),
      decoration: _miniCardDecoration(),
      child: TweenAnimationBuilder<double>(
        key: ValueKey('target_${slide.index}_$isActive'),
        tween: Tween(begin: isActive ? 0.0 : 0.78, end: 0.78),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '#1',
                      style: tt.labelSmall?.copyWith(
                        color: AppColors.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'CFD Jam Gadang',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Lokasi paling untung · 8 sesi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelMedium?.copyWith(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Rp 400 rb',
                    style: tt.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 6 : 8),
              Row(
                children: [
                  Text(
                    'Target',
                    style: tt.labelMedium?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: AppColors.primarySoft,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(progress * 100).round()}%',
                    style: tt.labelSmall?.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Chip melayang kecil di sudut atas panggung visual Onboarding.
class _FloatingChip extends StatelessWidget {
  const _FloatingChip({
    required this.label,
    required this.textColor,
    required this.compact,
    this.icon,
    this.iconColor,
    this.leading,
  });

  final String label;
  final Color textColor;
  final bool compact;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.inputBorder.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.10),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 5)],
          if (icon != null) ...[
            Icon(icon, size: 13, color: iconColor ?? textColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(fontSize: compact ? 10 : 11, color: textColor),
            ),
          ),
        ],
      ),
    );
  }
}
