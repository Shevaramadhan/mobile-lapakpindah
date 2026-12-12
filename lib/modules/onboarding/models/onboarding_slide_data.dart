import 'package:flutter/material.dart';

/// Data satu slide Onboarding (4 modul LapakPindah, selaras dengan desain Figma).
class OnboardingSlideData {
  const OnboardingSlideData({
    required this.index,
    required this.stepBadge,
    required this.title,
    required this.description,
    required this.svgAsset,
    required this.ctaLabel,
    required this.screenGradTop,
    required this.stageGradTop,
    required this.stageGradBot,
    required this.stageBorder,
    required this.orbColor,
    required this.stepBg,
    required this.stepFg,
  });

  final int index;
  final String stepBadge;
  final String title;
  final String description;
  final String svgAsset;
  final String ctaLabel;
  final Color screenGradTop;
  final Color stageGradTop;
  final Color stageGradBot;
  final Color stageBorder;
  final Color orbColor;
  final Color stepBg;
  final Color stepFg;

  static const List<OnboardingSlideData> slides = [
    OnboardingSlideData(
      index: 0,
      stepBadge: '01 · LOKASI & SESI',
      title: 'Kelola Lokasi &\nBuka Lapak Cepat',
      description: 'Simpan titik jualan favorit dengan GPS dan terima pengingat otomatis saat jam tutup.',
      svgAsset: 'assets/onboarding/slide_1_lokasi.svg',
      ctaLabel: 'Lanjut',
      screenGradTop: Color(0xFFFFF7EC),
      stageGradTop: Color(0xFFFFF2E0),
      stageGradBot: Color(0xFFFFFDF9),
      stageBorder: Color(0xFFEED7BE),
      orbColor: Color(0xFFB15F00),
      stepBg: Color(0xFFFBEEDD),
      stepFg: Color(0xFF8D4B00),
    ),
    OnboardingSlideData(
      index: 1,
      stepBadge: '02 · PENGELUARAN',
      title: 'Catat Biaya & Jaga\nBatas Pengeluaran',
      description: 'Simpan pengeluaran harian beserta foto nota dan terima peringatan saat mendekati batas biaya.',
      svgAsset: 'assets/onboarding/slide_2_pengeluaran.svg',
      ctaLabel: 'Lanjut',
      screenGradTop: Color(0xFFFFF4F1),
      stageGradTop: Color(0xFFFFEEEA),
      stageGradBot: Color(0xFFFFFDFC),
      stageBorder: Color(0xFFF1CFC7),
      orbColor: Color(0xFFBA1A1A),
      stepBg: Color(0xFFFEE2E2),
      stepFg: Color(0xFFBA1A1A),
    ),
    OnboardingSlideData(
      index: 2,
      stepBadge: '03 · PENJUALAN',
      title: 'Catat Penjualan &\nPantau Balik Modal',
      description: 'Input produk terjual sekali ketuk dari katalog dan dapatkan notifikasi otomatis saat balik modal.',
      svgAsset: 'assets/onboarding/slide_3_penjualan.svg',
      ctaLabel: 'Lanjut',
      screenGradTop: Color(0xFFEEFCF4),
      stageGradTop: Color(0xFFE4F8EC),
      stageGradBot: Color(0xFFFCFFFD),
      stageBorder: Color(0xFFBFE8D1),
      orbColor: Color(0xFF006948),
      stepBg: Color(0xFFE3F4EC),
      stepFg: Color(0xFF006948),
    ),
    OnboardingSlideData(
      index: 3,
      stepBadge: '04 · EVALUASI LOKASI',
      title: 'Temukan Lokasi Paling\nMenguntungkan',
      description: 'Bandingkan peringkat laba antar lokasi, pantau tren keuntungan, dan capai target labamu.',
      svgAsset: 'assets/onboarding/slide_4_evaluasi.svg',
      ctaLabel: 'Mulai Sekarang',
      screenGradTop: Color(0xFFFFF8E8),
      stageGradTop: Color(0xFFFFF3D6),
      stageGradBot: Color(0xFFFFFDF8),
      stageBorder: Color(0xFFEFD8A5),
      orbColor: Color(0xFFD97706),
      stepBg: Color(0xFFFEF3C7),
      stepFg: Color(0xFF8D4B00),
    ),
  ];
}
