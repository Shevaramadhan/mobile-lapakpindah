import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lapakpindah/main.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';

void main() {
  final later = DateTime.now().add(const Duration(hours: 4));

  group('SessionRepository', () {
    test('buka lapak → jadi sesi aktif; sesi kedua ditolak', () async {
      final repository = SessionRepository();
      final session = await repository.open(
        locationId: 'loc-a',
        plannedCloseTime: later,
      );
      expect(repository.activeSession?.id, session.id);

      expect(
        () => repository.open(locationId: 'loc-b', plannedCloseTime: later),
        throwsA(isA<SessionException>()),
      );
    });

    test('tutup lapak: jam tutup harus setelah jam buka', () async {
      final repository = SessionRepository();
      final session = await repository.open(
        locationId: 'loc-a',
        plannedCloseTime: later,
      );

      expect(
        () => repository.close(
          session.id,
          session.openTime.subtract(const Duration(minutes: 1)),
        ),
        throwsA(isA<SessionException>()),
      );

      final closed = await repository.close(session.id, DateTime.now());
      expect(closed.isActive, isFalse);
      expect(repository.activeSession, isNull);
      expect(repository.closedSessions, hasLength(1));
    });

    test('koreksi jam sesi yang sudah selesai', () async {
      final now = DateTime.now();
      final repository = SessionRepository(
        initialSessions: [
          SalesSession(
            id: 's1',
            locationId: 'loc-a',
            openTime: now.subtract(const Duration(hours: 5)),
            plannedCloseTime: now.subtract(const Duration(hours: 1)),
            closeTime: now.subtract(const Duration(hours: 1)),
          ),
        ],
      );

      final fixed = await repository.correctTimes(
        's1',
        openTime: now.subtract(const Duration(hours: 6)),
        closeTime: now.subtract(const Duration(hours: 2)),
      );
      expect(fixed.duration(now), const Duration(hours: 4));

      expect(
        () => repository.correctTimes(
          's1',
          openTime: now.subtract(const Duration(hours: 1)),
          closeTime: now.subtract(const Duration(hours: 2)),
        ),
        throwsA(isA<SessionException>()),
      );
    });
  });

  test('buka lapak mencatat biaya tetap lokasi otomatis (FR-08)', () async {
    final expenses = PengeluaranRepository()..resetForTesting();
    final vm = SessionViewModel(
      repository: SessionRepository(),
      expenseRepository: expenses,
    );

    final session = await vm.openSession(
      const Location(
        id: 'loc-cfd',
        name: 'CFD Jam Gadang',
        latitude: -0.3051,
        longitude: 100.3694,
      ),
      later,
    );
    expect(session, isNotNull);
    expect(vm.activeSession?.id, session!.id);

    final items = await expenses.fetchExpensesBySession(session.id);
    expect(items.map((e) => e.amount), unorderedEquals([10000, 50000]));
  });

  testWidgets('buka lapak dari Detail Lokasi lalu tutup dari banner', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      LapakPindahApp(
        locationRepository: LocationRepository(
          initialLocations: const [
            Location(
              id: 'loc-a',
              name: 'Pasar Kaget',
              latitude: -0.3051,
              longitude: 100.3694,
            ),
          ],
        ),
        sessionRepository: SessionRepository(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), '081234567890');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.text('Masuk'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.widgetWithText(InkWell, 'Lokasi'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Belum ada sesi berjalan'), findsOneWidget);
    expect(find.text('0 sesi'), findsOneWidget);

    await tester.tap(find.text('Pasar Kaget'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Detail Lokasi'), findsOneWidget);

    await tester.tap(find.text('Buka lapak di sini'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Rencana jam tutup'), findsOneWidget);
    await tester.tap(find.text('Mulai jualan'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sesi aktif di lokasi ini'), findsOneWidget);
    expect(find.text('Tutup lapak'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Sesi aktif'), findsOneWidget);
    expect(find.text('Sedang buka'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Tutup lapak'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Lama berjualan'), findsOneWidget);
    await tester.tap(find.text('Tutup sesi'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Belum ada sesi berjalan'), findsOneWidget);
    expect(find.textContaining('1 sesi'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byTooltip('Riwayat sesi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Riwayat Sesi'), findsOneWidget);
    expect(find.text('1 sesi ditemukan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
