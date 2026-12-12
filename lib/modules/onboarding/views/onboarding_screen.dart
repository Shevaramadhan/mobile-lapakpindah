import 'package:flutter/material.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';
import 'package:lapakpindah/modules/onboarding/models/onboarding_slide_data.dart';
import 'package:lapakpindah/modules/onboarding/services/onboarding_prefs.dart';
import 'package:lapakpindah/modules/onboarding/views/widgets/onboarding_hero_stage.dart';
import 'package:lapakpindah/routes/app_routes.dart';

/// Layar panduan awal (Onboarding) 4 slide sesuai 4 modul LapakPindah.
///
/// - Pembukaan pertama (`isReplay == false`): menandai panduan sudah dilihat lalu
///   mengarahkan ke [AppRoutes.login] (atau [AppRoutes.register]).
/// - Mode lihat ulang dari menu Profil (`isReplay == true`): menutup layar kembali
///   ke Beranda tanpa memutus sesi login aktif.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = OnboardingSlideData.slides;
  bool get _isLastPage => _currentPage == _slides.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish({String targetRoute = AppRoutes.login}) async {
    await OnboardingPrefs.markSeen();
    if (!mounted) return;
    if (widget.isReplay) {
      Navigator.pop(context);
      return;
    }
    Navigator.pushReplacementNamed(context, targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.48],
            colors: [slide.screenGradTop, AppColors.surfaceCard],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 680;
                  final vPad = compact ? 12.0 : 24.0;

                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: vPad,
                    ),
                    child: Column(
                      children: [
                        _buildBrandHeader(context),
                        SizedBox(height: compact ? 10 : 18),
                        Expanded(
                          child: PageView.builder(
                            key: const Key('onboarding_page_view'),
                            controller: _pageController,
                            itemCount: _slides.length,
                            onPageChanged: (index) {
                              setState(() => _currentPage = index);
                            },
                            itemBuilder: (context, index) {
                              final item = _slides[index];
                              return _buildSlideBody(
                                context,
                                item: item,
                                isActive: index == _currentPage,
                                compact: compact,
                              );
                            },
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 14),
                        _buildBottomControls(context, compact),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Header merek LapakPindah + tombol "Lewati" sesuai Figma.
  Widget _buildBrandHeader(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colorScheme.primary,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppColors.primaryDark),
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: AppColors.onPrimary,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'LapakPindah',
                style: textTheme.titleMedium?.copyWith(fontSize: 17),
              ),
              Text(
                'Cari lokasi paling untung',
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: _isLastPage ? 0.0 : 1.0,
          child: IgnorePointer(
            ignoring: _isLastPage,
            child: Material(
              color: AppColors.surfaceCard.withValues(alpha: 0.85),
              shape: StadiumBorder(
                side: BorderSide(
                  color: AppColors.inputBorder.withValues(alpha: 0.7),
                ),
              ),
              child: InkWell(
                key: const Key('onboarding_skip_button'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => _finish(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    widget.isReplay ? 'Tutup' : 'Lewati',
                    style: textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Isi satu slide: Hero Stage (fleksibel) + Step Badge + Judul + Deskripsi.
  Widget _buildSlideBody(
    BuildContext context, {
    required OnboardingSlideData item,
    required bool isActive,
    required bool compact,
  }) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 356),
              child: OnboardingHeroStage(slide: item, isActive: isActive),
            ),
          ),
        ),
        SizedBox(height: compact ? 10 : 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: item.stepBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            item.stepBadge,
            style: textTheme.labelSmall?.copyWith(
              color: item.stepFg,
              letterSpacing: 0.4,
            ),
          ),
        ),
        SizedBox(height: compact ? 6 : 11),
        Text(
          item.title,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(
            fontSize: compact ? 19 : 23,
            height: 1.26,
          ),
        ),
        SizedBox(height: compact ? 4 : 9),
        Text(
          item.description,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(
            fontSize: compact ? 12.5 : 14,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  /// Indikator titik elastis + tombol navigasi (Kembali & Lanjut/Mulai) + link bawah.
  Widget _buildBottomControls(BuildContext context, bool compact) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final slide = _slides[_currentPage];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 4 dot indikator elastis
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _slides.length; i++)
              GestureDetector(
                onTap: () => _goToPage(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _currentPage ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _currentPage
                        ? colorScheme.primary
                        : AppColors.inputBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: compact ? 12 : 18),
        Row(
          children: [
            if (_currentPage > 0) ...[
              SizedBox(
                width: 48,
                height: 48,
                child: OutlinedButton(
                  key: const Key('onboarding_back_button'),
                  onPressed: () => _goToPage(_currentPage - 1),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    side: const BorderSide(color: AppColors.inputBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  key: const Key('onboarding_next_button'),
                  onPressed: _isLastPage
                      ? () => _finish()
                      : () => _goToPage(_currentPage + 1),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Row(
                      key: ValueKey(slide.ctaLabel),
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _isLastPage && widget.isReplay
                                ? 'Kembali ke Beranda'
                                : slide.ctaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (!widget.isReplay) ...[
          SizedBox(height: compact ? 8 : 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _isLastPage
                      ? 'Siap jualan lebih terukur? '
                      : 'Sudah punya akun? ',
                  style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
                GestureDetector(
                  onTap: () => _finish(
                    targetRoute: _isLastPage
                        ? AppRoutes.register
                        : AppRoutes.login,
                  ),
                  child: Text(
                    _isLastPage ? 'Daftar akun' : 'Masuk',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
