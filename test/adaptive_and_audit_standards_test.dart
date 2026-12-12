import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_series.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_target.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/evaluation_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/profit_target_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/services/weekly_reminder_service.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/view_models/evaluation_view_model.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/evaluation_screen.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/target_result_screen.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/home/views/main_navigation_screen.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/penjualan/view_models/sale_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:provider/provider.dart';

class _NoopReminder implements WeeklyReminderService {
  @override
  Future<bool> isEnabled() async => false;
  @override
  Future<void> setEnabled(bool enabled) async {}
  @override
  Future<void> sendPreview() async {}
}

class _ThreeLocations extends LocationRepository {
  @override
  Future<List<Location>> fetchAll() async => const [
    Location(id: 'cfd', name: 'CFD Jam Gadang'),
    Location(id: 'kantor', name: 'Area Perkantoran'),
    Location(id: 'pasar', name: 'Pasar Raya'),
  ];
}

class _ThreeLocationEvalRepo extends EvaluationRepository {
  @override
  Future<List<SessionProfit>> fetchSessions() async => [
    SessionProfit(
      id: 's1',
      locationId: 'cfd',
      date: DateTime(2026, 12, 1),
      revenue: 500000,
      expense: 100000,
    ),
    SessionProfit(
      id: 's2',
      locationId: 'kantor',
      date: DateTime(2026, 12, 1),
      revenue: 350000,
      expense: 100000,
    ),
    SessionProfit(
      id: 's3',
      locationId: 'pasar',
      date: DateTime(2026, 12, 1),
      revenue: 220000,
      expense: 100000,
    ),
  ];
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget buildMainShell() {
    final locations = _ThreeLocations();
    final targets = ProfitTargetRepository();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthViewModel()),
        ChangeNotifierProvider(create: (_) => HomeViewModel()),
        ChangeNotifierProvider(
          create: (_) => LocationViewModel(repository: locations),
        ),
        // Modul 1: tab Lokasi membaca sesi jualan aktif dari SessionViewModel.
        ChangeNotifierProvider(create: (_) => SessionViewModel()),
        ChangeNotifierProvider(create: (_) => PengeluaranViewModel()),
        ChangeNotifierProvider(create: (_) => SaleViewModel()),
        ChangeNotifierProvider(
          create: (_) => EvaluationViewModel(
            locationsRepository: locations,
            repository: _ThreeLocationEvalRepo(),
            targetsRepository: targets,
            reminderService: _NoopReminder(),
            now: () => DateTime(2026, 12, 1),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MainNavigationScreen(),
      ),
    );
  }

  testWidgets(
    'MainNavigationScreen adaptif: Bottom Nav di HP (390px) & NavigationRail di tablet/desktop (1024px)',
    (tester) async {
      // 1. Layar HP compact → memakai bottom bar, bukan NavigationRail
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildMainShell());
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Beranda'), findsOneWidget);

      // 2. Layar tablet/desktop lebar → beralih ke NavigationRail adaptif
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pump();
      expect(find.byType(NavigationRail), findsOneWidget);

      // Berpindah ke tab Evaluasi melalui NavigationRail
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Evaluasi'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Evaluasi Lokasi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RankingCardContent menampilkan seluruh lokasi berperingkat (>2) dan dapat dipilih',
    (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final vm = EvaluationViewModel(
        locationsRepository: _ThreeLocations(),
        repository: _ThreeLocationEvalRepo(),
        targetsRepository: ProfitTargetRepository(),
        reminderService: _NoopReminder(),
        now: () => DateTime(2026, 12, 1),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<EvaluationViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const EvaluationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CFD Jam Gadang'), findsOneWidget);
      expect(find.text('Area Perkantoran'), findsOneWidget);
      expect(find.text('Pasar Raya'), findsOneWidget);

      await tester.tap(find.text('Pasar Raya'));
      await tester.pumpAndSettle();
      expect(vm.selectedLocationId, 'pasar');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('TargetResultScreen menampilkan teks penyimpanan yang akurat', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const TargetResultScreen(
          saved: SavedTarget(
            target: ProfitTarget(id: 1, locationId: 'cfd', amount: 300000),
            locationName: 'CFD Jam Gadang',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('Target Disimpan!'), findsOneWidget);
    expect(find.text('Target berhasil disimpan!'), findsNothing);
    expect(find.textContaining('tersimpan sementara'), findsNothing);
    expect(
      find.textContaining('Target laba berhasil disimpan'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'RankingCardContent menampilkan lokasi 0 sesi dengan Rp 0 dan dapat dipilih',
    (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final vm = EvaluationViewModel(
        locationsRepository: _ThreeLocations(),
        repository: EvaluationRepository(
          initialSessions: [
            SessionProfit(
              id: 's1',
              locationId: 'cfd',
              date: DateTime(2026, 12, 1),
              revenue: 200000,
              expense: 50000,
            ),
          ],
        ),
        targetsRepository: ProfitTargetRepository(),
        reminderService: _NoopReminder(),
        now: () => DateTime(2026, 12, 1),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<EvaluationViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const EvaluationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CFD Jam Gadang'), findsOneWidget);
      expect(find.text('Pasar Raya'), findsOneWidget);
      expect(find.text('0 sesi'), findsNWidgets(2));
      expect(find.text('BELUM ADA SESI'), findsNWidgets(2));

      await tester.tap(find.text('Pasar Raya'));
      await tester.pumpAndSettle();
      expect(vm.selectedLocationId, 'pasar');
      expect(vm.averageFor('pasar'), isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
