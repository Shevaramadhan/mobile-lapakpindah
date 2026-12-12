import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapakpindah/core/services/fcm_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/core/widgets/fcm_registration_card.dart';
import 'package:lapakpindah/core/widgets/skeleton_widgets.dart';
import 'package:lapakpindah/core/widgets/state_views.dart';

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
  });
}
