import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/main.dart';
import 'package:lapakpindah/modules/onboarding/services/onboarding_prefs.dart';
import 'package:lapakpindah/routes/app_routes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('OnboardingPrefs', () {
    test('menyimpan dan mereset status sudah lihat panduan', () async {
      expect(await OnboardingPrefs.hasSeen(), isFalse);
      await OnboardingPrefs.markSeen();
      expect(await OnboardingPrefs.hasSeen(), isTrue);
      await OnboardingPrefs.reset();
      expect(await OnboardingPrefs.hasSeen(), isFalse);
    });
  });

  group('OnboardingScreen (4 slide modul)', () {
    testWidgets(
      'menampilkan 4 slide modul tanpa overflow di HP 360x640 dan lanjut ke Login',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          const LapakPindahApp(initialRoute: AppRoutes.onboarding),
        );
        await tester.pumpAndSettle();

        // Slide 1 — Modul 1
        expect(find.text('01 · LOKASI & SESI'), findsOneWidget);
        expect(find.text('CFD Jam Gadang'), findsOneWidget);
        expect(find.byKey(const Key('onboarding_back_button')), findsNothing);

        // Lanjut ke Slide 2 — Modul 2
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('02 · PENGELUARAN'), findsOneWidget);
        expect(find.byKey(const Key('onboarding_back_button')), findsOneWidget);

        // Uji tombol kembali ke Slide 1 lalu maju lagi
        await tester.tap(find.byKey(const Key('onboarding_back_button')));
        await tester.pumpAndSettle();
        expect(find.text('01 · LOKASI & SESI'), findsOneWidget);

        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        // Lanjut ke Slide 3 — Modul 3
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('03 · PENJUALAN'), findsOneWidget);
        expect(find.text('Rp 560.000'), findsOneWidget);

        // Lanjut ke Slide 4 — Modul 4
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('04 · EVALUASI LOKASI'), findsOneWidget);
        expect(find.text('Mulai Sekarang'), findsOneWidget);

        // Selesai → simpan flag seen dan masuk ke halaman Login
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        expect(await OnboardingPrefs.hasSeen(), isTrue);
        expect(find.text('Masuk ke Akun'), findsOneWidget);
      },
    );

    testWidgets('tombol Lewati langsung menandai seen dan menuju Login', (
      tester,
    ) async {
      await tester.pumpWidget(
        const LapakPindahApp(initialRoute: AppRoutes.onboarding),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboarding_skip_button')));
      await tester.pumpAndSettle();

      expect(await OnboardingPrefs.hasSeen(), isTrue);
      expect(find.text('Masuk ke Akun'), findsOneWidget);
    });

    testWidgets(
      'mode lihat ulang (isReplay: true) kembali ke halaman sebelumnya saat ditutup',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            onGenerateRoute: AppRoutes.onGenerateRoute,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.onboarding,
                      arguments: true,
                    ),
                    child: const Text('Buka Panduan'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Panduan'));
        await tester.pumpAndSettle();

        expect(find.text('01 · LOKASI & SESI'), findsOneWidget);
        expect(find.text('Tutup'), findsOneWidget);

        await tester.tap(find.byKey(const Key('onboarding_skip_button')));
        await tester.pumpAndSettle();

        expect(find.text('Buka Panduan'), findsOneWidget);
      },
    );
  });
}
