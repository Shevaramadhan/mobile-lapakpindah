import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapakpindah/core/services/fcm_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/core/widgets/fcm_registration_card.dart';
import 'package:lapakpindah/routes/app_routes.dart';

void main() {
  group('FcmService.resolveTarget (routing 4 modul)', () {
    test('target_laba dengan locationId mengarah ke form target laba', () {
      final target = FcmService.resolveTarget({
        'type': 'target_laba',
        'locationId': 'demo-cfd',
      });
      expect(target.hasAction, isTrue);
      expect(target.tabIndex, 4);
      expect(target.routeName, AppRoutes.targetForm);
      expect(target.arguments, 'demo-cfd');
    });

    test('target_laba mendukung kunci itemId dan fallback tab Evaluasi', () {
      final withItemId = FcmService.resolveTarget({
        'type': 'target_laba',
        'itemId': 'loc-9',
      });
      expect(withItemId.routeName, AppRoutes.targetForm);
      expect(withItemId.arguments, 'loc-9');

      final withoutId = FcmService.resolveTarget({'type': 'target_laba'});
      expect(withoutId.tabIndex, 4);
      expect(withoutId.routeName, isNull);
    });

    test('type modul 1, 2, dan 3 mengarah ke tab masing-masing', () {
      expect(FcmService.resolveTarget({'type': 'tutup_lapak'}).tabIndex, 1);
      expect(
        FcmService.resolveTarget({'type': 'batas_pengeluaran'}).tabIndex,
        2,
      );
      expect(FcmService.resolveTarget({'type': 'balik_modal'}).tabIndex, 3);
    });

    test('payload kosong atau tidak dikenal tidak memicu navigasi', () {
      expect(FcmService.resolveTarget({}).hasAction, isFalse);
      expect(
        FcmService.resolveTarget({'type': 'tidak_dikenal'}).hasAction,
        isFalse,
      );
    });
  });

  group('FcmService pending payload (kondisi terminated)', () {
    test(
      'payload sebelum home siap ditahan lalu dijalankan saat markHomeReady',
      () {
        final key = GlobalKey<NavigatorState>();
        final service = FcmService(key);
        addTearDown(service.dispose);

        final handled = service.handlePayload({'type': 'batas_pengeluaran'});
        expect(handled, isTrue);
        expect(service.requestedTab.value, isNull);

        service.markHomeReady();
        expect(service.requestedTab.value, 2);

        service.clearRequestedTab();
        expect(service.requestedTab.value, isNull);
      },
    );
  });

  group('FcmRegistrationCard widget', () {
    testWidgets('menampilkan status izin, FID, dan menyalin FID ke clipboard', (
      tester,
    ) async {
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final service = FcmService(GlobalKey<NavigatorState>());
      addTearDown(service.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: FcmRegistrationCard(service: service)),
        ),
      );

      expect(find.text('Status Perangkat FCM'), findsOneWidget);
      expect(find.text('Izin notifikasi: Belum diketahui'), findsOneWidget);

      service.authorizationStatus.value = AuthorizationStatus.authorized;
      service.installationId.value = 'fid-lapakpindah-12345';
      await tester.pump();

      expect(
        find.text('Izin notifikasi: Diizinkan (authorized)'),
        findsOneWidget,
      );
      expect(find.text('fid-lapakpindah-12345'), findsOneWidget);

      await tester.tap(find.text('Salin Installation ID'));
      await tester.pumpAndSettle();

      expect(copiedText, 'fid-lapakpindah-12345');
      expect(find.text('Installation ID berhasil disalin'), findsOneWidget);
    });
  });
}
