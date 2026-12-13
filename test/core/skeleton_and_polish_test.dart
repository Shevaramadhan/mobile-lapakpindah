import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/fcm_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/core/widgets/fcm_registration_card.dart';
import 'package:lapakpindah/core/widgets/skeleton_widgets.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/home/views/home_screen.dart';

void main() {
  group('Skeleton wireframe loading & state views', () {
    testWidgets(
      'LoadingView default merender SkeletonListView tanpa overflow di layar 360x640',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: LoadingView(message: 'Memuat lokasi...'),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(SkeletonListView), findsOneWidget);
        expect(find.byType(ShimmerScope), findsOneWidget);
        expect(find.text('Memuat lokasi...'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LoadingView compact merender LinearProgressIndicator untuk cek sesi awal',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: LoadingView(
                message: 'Membuka LapakPindah...',
                compact: true,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('Membuka LapakPindah...'), findsOneWidget);
        expect(find.byType(SkeletonListView), findsNothing);
      },
    );

    testWidgets(
      'HomeSkeletonView, EvaluationSkeletonView, dan FormSkeletonView aman di 360x640 & hormati disableAnimations',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        for (final widget in const [
          HomeSkeletonView(),
          EvaluationSkeletonView(),
          FormSkeletonView(message: 'Memuat form...'),
        ]) {
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                disableAnimations: true,
              ),
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: Scaffold(body: widget),
              ),
            ),
          );
          await tester.pump();
          expect(find.byType(SkeletonBox), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'FcmRegistrationCard mode ringkas (initiallyExpanded: false) dapat dibuka 1 ketukan',
      (tester) async {
        final service = FcmService(GlobalKey<NavigatorState>());
        service.installationId.value = 'fid-compact-test-999';
        addTearDown(service.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: FcmRegistrationCard(
                service: service,
                initiallyExpanded: false,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Status Perangkat FCM'), findsOneWidget);
        expect(find.text('fid-compact-test-999'), findsNothing);

        await tester.tap(find.text('Status Perangkat FCM'));
        await tester.pumpAndSettle();

        expect(find.text('fid-compact-test-999'), findsOneWidget);
        expect(find.text('Salin Installation ID'), findsOneWidget);
      },
    );

    testWidgets(
      'HomeScreen muat 1 layar (390x844) tanpa perlu scroll dan FCM dapat dibuka dari menu Profil',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthViewModel()),
              ChangeNotifierProvider(
                create: (_) =>
                    HomeViewModel(repository: _ActiveSessionHomeRepository()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();

        // Seluruh 4 bagian Beranda termasuk baris bawah ModuleGrid harus mengisi layar seimbang tanpa scroll
        final evalRect = tester.getRect(find.text('Evaluasi Lokasi'));
        expect(evalRect.bottom, lessThanOrEqualTo(844));
        expect(evalRect.bottom, greaterThan(720));
        expect(find.text('Lapak sedang buka'), findsOneWidget);
        expect(find.text('Rp 400.000'), findsOneWidget);

        // Panel Profil Akun terbuka dari ikon Profil di AppBar (tanpa menu debug Simulasikan error)
        await tester.tap(find.byTooltip('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Pemilik Lapak'), findsOneWidget);
        expect(find.text('Panduan Aplikasi'), findsOneWidget);
        expect(find.text('Tentang LapakPindah'), findsOneWidget);
        expect(find.text('Keluar dari Akun'), findsOneWidget);
        expect(find.text('Simulasikan error'), findsNothing);

        // Info perangkat FCM tetap dapat diakses rapi di dalam Tentang LapakPindah
        await tester.tap(find.text('Tentang LapakPindah'));
        await tester.pumpAndSettle();
        expect(find.byType(FcmRegistrationCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

/// Sumber data Beranda untuk test tata letak: lapak sedang buka dengan angka
/// tetap (penjualan Rp 560.000, pengeluaran Rp 160.000 → bersih Rp 400.000).
/// Dipakai karena HomeRepository asli kini membaca sesi dari Modul 1, dan test
/// ini hanya menguji tampilan Beranda, bukan datanya.
class _ActiveSessionHomeRepository extends HomeRepository {
  @override
  Future<DashboardSummary> fetchSummary({bool simulateError = false}) async {
    final today = DateTime.now();
    return DashboardSummary(
      isSessionActive: true,
      locationName: 'CFD Jam Gadang',
      latitude: -0.3051,
      longitude: 100.3694,
      openTime: DateTime(today.year, today.month, today.day, 6, 10),
      plannedCloseTime: DateTime(today.year, today.month, today.day, 10, 30),
      totalSales: 560000,
      totalExpense: 160000,
    );
  }
}
