// Test tampilan rute ke lokasi (FR-04) di Detail Lokasi, Daftar Lokasi,
// dan Beranda. Rute tampil di peta aplikasi (tanpa Google Maps).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/core/widgets/location_map.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/home/models/dashboard_summary.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/home/view_models/home_view_model.dart';
import 'package:lapakpindah/modules/home/views/home_screen.dart';
import 'package:lapakpindah/modules/home/views/widgets/trip_card.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/trip_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_detail_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_list_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/location_card.dart';
import 'package:lapakpindah/routes/app_routes.dart';

import 'trip_fakes.dart';

/// Semua ViewModel Modul 1 + perjalanan, dengan GPS & OSRM palsu.
class _Env {
  _Env({List<SalesSession> sessions = const [], FakeGps? gps, FakeOsrm? osrm})
    : gps = gps ?? FakeGps(),
      osrm = osrm ?? FakeOsrm() {
    locationVm = LocationViewModel(
      repository: LocationRepository(
        initialLocations: [jamGadang, perkantoran, tanpaKoordinat],
      ),
    );
    sessionVm = SessionViewModel(
      repository: SessionRepository(initialSessions: sessions),
      expenseRepository: NoExpenses(),
      reminderService: QuietReminders(),
    );
    trip = TripViewModel(
      locationService: LocationService(adapter: this.gps),
      routeService: this.osrm.service,
      sessions: sessionVm,
      locations: locationVm,
    );
  }

  final FakeGps gps;
  final FakeOsrm osrm;
  late final LocationViewModel locationVm;
  late final SessionViewModel sessionVm;
  late final TripViewModel trip;

  Widget wrap(Widget home, {List<SingleChildWidget> extra = const []}) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: locationVm),
          ChangeNotifierProvider.value(value: sessionVm),
          ChangeNotifierProvider.value(value: trip),
          ...extra,
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: home,
        ),
      );

  void dispose() {
    trip.dispose();
    sessionVm.dispose();
    locationVm.dispose();
  }
}

/// Sesi yang sedang buka di [location].
SalesSession _openAt(Location location) {
  final now = DateTime.now();
  return SalesSession(
    id: 's-open',
    locationId: location.id,
    openTime: now.subtract(const Duration(hours: 1)),
    plannedCloseTime: now.add(const Duration(hours: 3)),
  );
}

/// Beranda tanpa lapak buka.
class _ClosedHomeRepository extends HomeRepository {
  @override
  Future<DashboardSummary> fetchSummary({bool simulateError = false}) async =>
      DashboardSummary.closed;
}

Future<void> _pumpDetail(
  WidgetTester tester,
  _Env env,
  Location location,
) async {
  await tester.pumpWidget(env.wrap(LocationDetailScreen(location: location)));
  await tester.pump();
}

/// Tombol Rute di kartu info Detail Lokasi.
FilledButton _routeButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.ancestor(
    of: find.text('Rute ke lokasi'),
    matching: find.byWidgetPredicate((w) => w is FilledButton),
  ),
);

void main() {
  // ── Detail Lokasi ──
  group('Detail Lokasi: tombol Rute ke lokasi', () {
    testWidgets('Rute → titik biru & garis rute di peta, lalu Hentikan rute', (
      tester,
    ) async {
      final env = _Env();
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, jamGadang);
      expect(find.textContaining('Google Maps'), findsNothing);

      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pump();
      await tester.pump();

      expect(find.text('3,2 km · ± 9 menit'), findsOneWidget);
      expect(find.text('Hentikan rute'), findsOneWidget);
      var map = tester.widget<LocationMap>(find.byType(LocationMap));
      expect(map.userPosition, padang);
      expect(map.routePoints, hasLength(3));
      expect(map.routeIsStraight, isFalse);

      await tester.tap(find.text('Hentikan rute'));
      await tester.pump();

      expect(env.trip.isActive, isFalse);
      expect(find.text('Rute ke lokasi'), findsOneWidget);
      map = tester.widget<LocationMap>(find.byType(LocationMap));
      expect(map.userPosition, isNull);
      expect(map.routePoints, isNull);
    });

    testWidgets('selama rute dihitung: tombol "Menghitung rute…"', (
      tester,
    ) async {
      final env = _Env(osrm: FakeOsrm(delay: const Duration(seconds: 2)));
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, jamGadang);

      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pump();

      expect(find.text('Menghitung rute…'), findsOneWidget);
      expect(find.text('Hentikan rute'), findsNothing);

      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Hentikan rute'), findsOneWidget);
    });

    testWidgets('rute jalan gagal → garis lurus + keterangan', (tester) async {
      final env = _Env(osrm: FakeOsrm(fail: true));
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, jamGadang);

      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Jarak garis lurus'), findsOneWidget);
      expect(
        find.textContaining('Rute jalan tidak dapat dimuat'),
        findsOneWidget,
      );
      final map = tester.widget<LocationMap>(find.byType(LocationMap));
      expect(map.routeIsStraight, isTrue);
    });

    testWidgets('sudah tiba → pesan tiba + Selesai', (tester) async {
      final env = _Env();
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, jamGadang);
      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pump();
      await tester.pump();

      env.gps.moveTo(dekatJamGadang);
      await tester.pump();
      await tester.pump();

      expect(
        find.text(
          'Kamu sudah tiba. Tekan Buka lapak di sini untuk mulai berjualan.',
        ),
        findsOneWidget,
      );
      expect(find.text('Hentikan rute'), findsNothing);
      // Garis rute hilang, titik biru tetap
      final map = tester.widget<LocationMap>(find.byType(LocationMap));
      expect(map.routePoints, isNull);
      expect(map.userPosition, dekatJamGadang);

      await tester.tap(find.text('Selesai'));
      await tester.pump();
      expect(find.text('Rute ke lokasi'), findsOneWidget);
    });

    testWidgets('tanpa koordinat: tombol Rute nonaktif + petunjuk', (
      tester,
    ) async {
      final env = _Env();
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, tanpaKoordinat);

      expect(_routeButton(tester).onPressed, isNull);
      expect(find.textContaining('Tandai koordinat lewat GPS'), findsOneWidget);
      expect(find.text('Bagikan'), findsNothing); // Out of Scope PRD v2
    });

    testWidgets('lapak buka di lokasi ini: tombol Rute disembunyikan', (
      tester,
    ) async {
      final env = _Env(sessions: [_openAt(jamGadang)]);
      addTearDown(env.dispose);
      unawaited(env.sessionVm.loadSessions());
      await _pumpDetail(tester, env, jamGadang);
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Tutup lapak'), findsOneWidget);
      expect(find.text('Rute ke lokasi'), findsNothing);
    });

    testWidgets('lapak buka di lokasi lain: tombol Rute nonaktif', (
      tester,
    ) async {
      final env = _Env(sessions: [_openAt(jamGadang)]);
      addTearDown(env.dispose);
      unawaited(env.sessionVm.loadSessions());
      await _pumpDetail(tester, env, perkantoran);
      await tester.pump(const Duration(seconds: 1));

      expect(_routeButton(tester).onPressed, isNull);
      // Di bawah tombol Rute dan di bar bawah (tombol Buka lapak)
      expect(
        find.text('Tutup lapak di CFD Jam Gadang dulu.'),
        findsNWidgets(2),
      );
    });

    testWidgets('izin lokasi ditolak → SnackBar pesan rute', (tester) async {
      final env = _Env(gps: FakeGps(permission: LocationPermission.denied));
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, jamGadang);

      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pump();
      await tester.pump();

      expect(
        find.text(
          'Izin lokasi ditolak. Izinkan akses lokasi untuk melihat rute.',
        ),
        findsOneWidget,
      );
      expect(find.text('Rute ke lokasi'), findsOneWidget);
    });

    testWidgets('rute ke lokasi lain: dialog "Ganti rute?" (Batal / Ganti)', (
      tester,
    ) async {
      final env = _Env();
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, perkantoran);
      unawaited(env.trip.start(jamGadang));
      await tester.pump();

      // Detail lokasi lain tetap menawarkan "Rute ke lokasi" → tanya dulu
      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pumpAndSettle();
      expect(find.text('Ganti rute?'), findsOneWidget);
      expect(
        find.text('Rute ke CFD Jam Gadang akan dihentikan.'),
        findsOneWidget,
      );

      // Batal → perjalanan lama tetap jalan
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Ganti rute?'), findsNothing);
      expect(env.trip.target?.id, jamGadang.id);
      expect(find.text('Rute ke lokasi'), findsOneWidget);

      // Ganti → rute ke lokasi ini
      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ganti'));
      await tester.pump();
      await tester.pump();

      expect(env.trip.target?.id, perkantoran.id);
      expect(find.text('Hentikan rute'), findsOneWidget);
    });

    testWidgets('tanpa perjalanan lain: Rute langsung jalan, tanpa dialog', (
      tester,
    ) async {
      final env = _Env();
      addTearDown(env.dispose);
      await _pumpDetail(tester, env, jamGadang);

      await tester.tap(find.text('Rute ke lokasi'));
      await tester.pump();

      expect(find.text('Ganti rute?'), findsNothing);
    });
  });

  // ── Tombol peta ──
  group('Tombol peta', () {
    Future<void> pumpMap(WidgetTester tester, {bool withUser = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 300,
                child: LocationMap(
                  latitude: jamGadang.latitude!,
                  longitude: jamGadang.longitude!,
                  userPosition: withUser ? padang : null,
                ),
              ),
            ),
          ),
        );

    testWidgets('tanpa perjalanan: satu tombol "Kembali ke titik lapak"', (
      tester,
    ) async {
      await pumpMap(tester);

      expect(find.byTooltip('Kembali ke titik lapak'), findsOneWidget);
      expect(find.byTooltip('Posisi saya'), findsNothing);
      expect(find.byTooltip('Lihat seluruh rute'), findsNothing);
    });

    testWidgets('saat perjalanan: "Posisi saya" & "Lihat seluruh rute"', (
      tester,
    ) async {
      await pumpMap(tester, withUser: true);

      expect(find.byTooltip('Kembali ke titik lapak'), findsNothing);
      await tester.tap(find.byTooltip('Posisi saya'));
      await tester.pump();
      await tester.tap(find.byTooltip('Lihat seluruh rute'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  // ── Daftar Lokasi ──
  group('Daftar Lokasi: chip perjalanan', () {
    testWidgets(
      'chip "Menuju ke sini" hanya di kartu tujuan, hilang saat tiba',
      (tester) async {
        final env = _Env();
        addTearDown(env.dispose);
        await tester.pumpWidget(env.wrap(const LocationListScreen()));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Menuju ke sini'), findsNothing);

        unawaited(env.trip.start(jamGadang));
        await tester.pump();
        await tester.pump();

        final jamGadangCard = find.ancestor(
          of: find.text('CFD Jam Gadang'),
          matching: find.byType(LocationCard),
        );
        expect(find.text('Menuju ke sini'), findsOneWidget);
        expect(
          find.descendant(
            of: jamGadangCard,
            matching: find.text('Menuju ke sini'),
          ),
          findsOneWidget,
        );

        env.gps.moveTo(dekatJamGadang);
        await tester.pump();
        await tester.pump();
        expect(find.text('Menuju ke sini'), findsNothing);
      },
    );

    testWidgets('chip status selalu di baris bawah ringkasan sesi', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                LocationCard(
                  location: jamGadang,
                  sessionSummary: '3 sesi · terakhir kemarin',
                  isOpen: true,
                  onTap: () {},
                ),
                LocationCard(
                  location: perkantoran,
                  sessionSummary: '1 sesi',
                  isOpen: false,
                  isHeadingHere: true,
                  onTap: () {},
                ),
                LocationCard(
                  location: tanpaKoordinat,
                  sessionSummary: '0 sesi',
                  isOpen: false,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );

      for (final (summary, chip) in [
        ('3 sesi · terakhir kemarin', 'Sedang buka'),
        ('1 sesi', 'Menuju ke sini'),
        ('0 sesi', 'Koordinat belum ditandai'),
      ]) {
        final summaryRect = tester.getRect(find.text(summary));
        final chipRect = tester.getRect(find.text(chip));
        expect(chipRect.top, greaterThan(summaryRect.bottom), reason: chip);
      }
    });
  });

  // ── Beranda ──
  group('Beranda: kartu perjalanan', () {
    Future<int Function()> pumpTripCard(WidgetTester tester, _Env env) async {
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ListenableBuilder(
              listenable: env.trip,
              builder: (_, _) =>
                  TripCard(trip: env.trip, onOpenLocation: () => opened++),
            ),
          ),
        ),
      );
      return () => opened;
    }

    testWidgets('menuju: jarak & waktu, Lihat lokasi, Hentikan rute', (
      tester,
    ) async {
      final env = _Env();
      addTearDown(env.dispose);
      unawaited(env.trip.start(jamGadang));
      final opened = await pumpTripCard(tester, env);
      await tester.pump();

      expect(find.text('Menuju CFD Jam Gadang'), findsOneWidget);
      expect(find.text('3,2 km · ± 9 menit'), findsOneWidget);
      final map = tester.widget<LocationMap>(find.byType(LocationMap));
      expect(map.userPosition, padang);
      expect(map.routePoints, isNotNull);

      await tester.tap(find.text('Lihat lokasi'));
      expect(opened(), 1);

      await tester.tap(find.text('Hentikan rute'));
      await tester.pump();
      expect(env.trip.isActive, isFalse);
    });

    testWidgets('sudah tiba: Buka lapak & Selesai', (tester) async {
      final env = _Env();
      addTearDown(env.dispose);
      unawaited(env.trip.start(jamGadang));
      final opened = await pumpTripCard(tester, env);
      await tester.pump();

      env.gps.moveTo(dekatJamGadang);
      await tester.pump();
      await tester.pump();

      expect(find.text('Kamu sudah tiba di CFD Jam Gadang'), findsOneWidget);
      expect(find.text('Lihat lokasi'), findsNothing);

      await tester.tap(find.text('Buka lapak'));
      expect(opened(), 1);

      await tester.tap(find.text('Selesai'));
      await tester.pump();
      expect(env.trip.isActive, isFalse);
    });

    testWidgets(
      'HomeScreen: kartu perjalanan menggantikan "Belum ada sesi", tetap 1 layar',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final env = _Env();
        addTearDown(env.dispose);
        await tester.pumpWidget(
          env.wrap(
            const HomeScreen(),
            extra: [
              ChangeNotifierProvider(create: (_) => AuthViewModel()),
              ChangeNotifierProvider(
                create: (_) =>
                    HomeViewModel(repository: _ClosedHomeRepository()),
              ),
            ],
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Belum ada sesi jualan'), findsOneWidget);

        unawaited(env.trip.start(jamGadang));
        await tester.pump();
        await tester.pump();

        expect(find.text('Belum ada sesi jualan'), findsNothing);
        expect(find.byType(TripCard), findsOneWidget);
        // Beranda tetap pas 1 layar (baris bawah kartu modul terlihat)
        expect(
          tester.getRect(find.text('Evaluasi Lokasi')).bottom,
          lessThanOrEqualTo(844),
        );

        // "Lihat lokasi" → Detail Lokasi tujuan
        await tester.tap(find.text('Lihat lokasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Detail Lokasi'), findsOneWidget);
        expect(find.text('Hentikan rute'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
