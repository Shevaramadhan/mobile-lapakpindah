import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/widgets/not_found_screen.dart';
import 'package:lapakpindah/modules/pengeluaran/views/tambah_pengeluaran_screen.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/modules/penjualan/views/product_catalog_screen.dart';
import 'package:lapakpindah/modules/penjualan/views/product_form_screen.dart';
import 'package:lapakpindah/modules/penjualan/views/sale_history_screen.dart';
import 'package:lapakpindah/routes/app_routes.dart';

void main() {
  group('AppRoutes bersama untuk Modul 2 & Modul 3', () {
    Widget buildTestApp({required String initialRoute, Object? arguments}) {
      return ChangeNotifierProvider(
        key: UniqueKey(),
        create: (_) => SaleViewModel(),
        child: MaterialApp(
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          onUnknownRoute: AppRoutes.onUnknownRoute,
          onGenerateInitialRoutes: (_) {
            final settings = RouteSettings(
              name: initialRoute,
              arguments: arguments,
            );
            final generated = AppRoutes.onGenerateRoute(settings);
            if (generated != null) return [generated];
            final builder = AppRoutes.routes[initialRoute];
            if (builder != null) {
              return [
                MaterialPageRoute<void>(settings: settings, builder: builder),
              ];
            }
            return [AppRoutes.onUnknownRoute(settings)];
          },
        ),
      );
    }

    testWidgets(
      'AppRoutes.expenseForm membuka TambahPengeluaranScreen dengan sessionId valid',
      (tester) async {
        await tester.pumpWidget(
          buildTestApp(
            initialRoute: AppRoutes.expenseForm,
            arguments: 'session-42',
          ),
        );
        await tester.pump();

        expect(find.byType(TambahPengeluaranScreen), findsOneWidget);
        expect(find.byType(NotFoundScreen), findsNothing);
      },
    );

    testWidgets(
      'AppRoutes.expenseForm menampilkan NotFoundScreen jika argumen kosong/salah',
      (tester) async {
        await tester.pumpWidget(
          buildTestApp(initialRoute: AppRoutes.expenseForm, arguments: '   '),
        );
        await tester.pump();

        expect(find.byType(NotFoundScreen), findsOneWidget);
      },
    );

    testWidgets(
      'AppRoutes.saleHistory dan AppRoutes.productCatalog membuka layar Modul 3',
      (tester) async {
        await tester.pumpWidget(
          buildTestApp(initialRoute: AppRoutes.saleHistory),
        );
        await tester.pump();
        expect(find.byType(SaleHistoryScreen), findsOneWidget);

        await tester.pumpWidget(
          buildTestApp(initialRoute: AppRoutes.productCatalog),
        );
        await tester.pump();
        expect(find.byType(ProductCatalogScreen), findsOneWidget);
      },
    );

    testWidgets(
      'AppRoutes.productForm mendukung mode tambah (null), edit (Product), dan fallback argumen salah',
      (tester) async {
        await tester.pumpWidget(
          buildTestApp(initialRoute: AppRoutes.productForm),
        );
        await tester.pump();
        expect(find.byType(ProductFormScreen), findsOneWidget);

        const sampleProduct = Product(
          id: 99,
          name: 'Kopi Susu',
          sellingPrice: 8000,
        );
        await tester.pumpWidget(
          buildTestApp(
            initialRoute: AppRoutes.productForm,
            arguments: sampleProduct,
          ),
        );
        await tester.pump();
        expect(find.byType(ProductFormScreen), findsOneWidget);
        expect(find.text('Kopi Susu'), findsOneWidget);

        await tester.pumpWidget(
          buildTestApp(initialRoute: AppRoutes.productForm, arguments: 12345),
        );
        await tester.pump();
        expect(find.byType(NotFoundScreen), findsOneWidget);
      },
    );
  });

  group('NotificationService helper FR-05 & FR-15', () {
    test('resolveSessionCloseSchedule mengembalikan jadwal jika waktu di masa depan dan null jika sudah lewat', () {
      final now = DateTime(2026, 12, 11, 10, 0);
      final futureClose = DateTime(2026, 12, 11, 16, 30);
      final pastClose = DateTime(2026, 12, 11, 9, 0);

      final scheduled = NotificationService.resolveSessionCloseSchedule(
        plannedCloseAt: futureClose,
        now: now,
      );
      expect(scheduled, isNotNull);
      expect(scheduled!.hour, 16);
      expect(scheduled.minute, 30);

      final pastResult = NotificationService.resolveSessionCloseSchedule(
        plannedCloseAt: pastClose,
        now: now,
      );
      expect(pastResult, isNull);
    });

    test('ID notifikasi FR-05, FR-15, dan FR-20 deterministik serta berada di rentang berbeda', () {
      final closeId = NotificationService.sessionCloseNotificationId('sesi-1');
      final closeIdAgain = NotificationService.sessionCloseNotificationId(
        'sesi-1',
      );
      final breakEvenId = NotificationService.breakEvenNotificationId('sesi-1');

      expect(closeId, equals(closeIdAgain));
      expect(closeId, inInclusiveRange(100000, 199999));
      expect(breakEvenId, inInclusiveRange(300000, 399999));
      expect(closeId, isNot(equals(breakEvenId)));
      expect(
        closeId,
        isNot(equals(NotificationService.weeklyEvaluationNotificationId)),
      );
      expect(
        breakEvenId,
        isNot(equals(NotificationService.weeklyEvaluationNotificationId)),
      );
    });
  });
}
