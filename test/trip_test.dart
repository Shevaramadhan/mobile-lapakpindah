// Test rute ke lokasi (FR-04): RouteService (OSRM + garis lurus),
// format jarak/waktu, dan alur perjalanan di TripViewModel.

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/route_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/trip_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_format.dart';

import 'trip_fakes.dart';

final _lapak = LatLng(jamGadang.latitude!, jamGadang.longitude!);

void main() {
  // TripViewModel memantau siklus hidup aplikasi (WidgetsBinding)
  TestWidgetsFlutterBinding.ensureInitialized();

  // ── RouteService ──
  group('RouteService (OSRM)', () {
    test('rute jalan dari OSRM: titik, jarak, dan waktu', () async {
      final osrm = FakeOsrm();
      final route = await osrm.service.route(padang, _lapak);

      expect(route.isStraightLine, isFalse);
      expect(route.distanceMeters, 3240);
      expect(route.durationSeconds, 540);
      // OSRM memakai urutan bujur,lintang → dibalik jadi LatLng
      expect(route.points.first, LatLng(-0.9471, 100.4172));
      expect(route.points.last, _lapak);

      final url = osrm.requests.single;
      expect(url.host, 'router.project-osrm.org');
      expect(url.path, '/route/v1/driving/100.4172,-0.9471;100.3694,-0.3051');
      expect(url.queryParameters, {
        'overview': 'full',
        'geometries': 'geojson',
      });
    });

    test('server gagal → garis lurus, jarak dihitung di HP', () async {
      final route = await FakeOsrm(fail: true).service.route(padang, _lapak);

      expect(route.isStraightLine, isTrue);
      expect(route.points, [padang, _lapak]);
      expect(route.durationSeconds, isNull);
      expect(
        route.distanceMeters,
        closeTo(straightDistance(padang, _lapak), 1),
      );
      expect(route.distanceMeters, greaterThan(70000)); // Padang–Bukittinggi
    });

    test('jawaban bukan rute (code != Ok) → garis lurus', () async {
      final service = RouteService(
        client: MockClient(
          (_) async => http.Response(jsonEncode({'code': 'NoRoute'}), 200),
        ),
      );
      expect((await service.route(padang, _lapak)).isStraightLine, isTrue);
    });

    test('server terlalu lama → garis lurus', () async {
      final service = RouteService(
        timeout: const Duration(milliseconds: 20),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response(jsonEncode(FakeOsrm.osrmBody()), 200);
        }),
      );
      expect((await service.route(padang, _lapak)).isStraightLine, isTrue);
    });

    test('tanpa internet → garis lurus', () async {
      final service = RouteService(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      expect((await service.route(padang, _lapak)).isStraightLine, isTrue);
    });
  });

  // ── Format ──
  group('format jarak & waktu tempuh', () {
    test('jarak', () {
      expect(formatDistance(437), '440 m');
      expect(formatDistance(3240), '3,2 km');
      expect(formatDistance(125400), '125 km');
    });

    test('waktu tempuh', () {
      expect(formatTravelTime(20), '± 1 menit');
      expect(formatTravelTime(540), '± 9 menit');
      expect(formatTravelTime(3600), '± 1 jam');
      expect(formatTravelTime(3900), '± 1 jam 5 menit');
    });
  });

  // ── TripViewModel ──
  group('TripViewModel', () {
    late FakeGps gps;
    late FakeOsrm osrm;
    late DateTime now;
    late TripViewModel trip;

    TripViewModel makeTrip({
      SessionViewModel? sessions,
      LocationViewModel? locations,
    }) => TripViewModel(
      locationService: LocationService(adapter: gps),
      routeService: osrm.service,
      sessions: sessions,
      locations: locations,
      clock: () => now,
    );

    setUp(() {
      gps = FakeGps();
      osrm = FakeOsrm();
      now = DateTime(2026, 12, 13, 8);
      trip = makeTrip();
    });

    tearDown(() => trip.dispose());

    test('mulai: menuju lokasi dengan rute OSRM, GPS dipantau', () async {
      expect(await trip.start(jamGadang), isTrue);
      await settle();

      expect(trip.status, TripStatus.enRoute);
      expect(trip.target?.id, jamGadang.id);
      expect(trip.position, padang);
      expect(trip.route?.isStraightLine, isFalse);
      expect(trip.isHeadingTo(jamGadang.id), isTrue);
      expect(trip.isHeadingTo(perkantoran.id), isFalse);
      expect(gps.isListening, isTrue);
    });

    test('status "starting" selama posisi & rute dihitung', () async {
      final started = trip.start(jamGadang);
      expect(trip.status, TripStatus.starting);
      expect(trip.isHeadingTo(jamGadang.id), isTrue);
      await started;
      expect(trip.status, TripStatus.enRoute);
    });

    test('rute gagal → garis lurus yang ikut titik biru', () async {
      osrm.fail = true;
      await trip.start(jamGadang);
      await settle();
      expect(trip.route?.isStraightLine, isTrue);

      final moved = northOf(padang, 20);
      gps.moveTo(moved);
      await settle();

      expect(trip.position, moved);
      expect(trip.route?.points, [moved, _lapak]);
    });

    test('masuk lingkaran 60 m → sudah tiba, GPS berhenti', () async {
      await trip.start(jamGadang);
      await settle();

      gps.moveTo(dekatJamGadang);
      await settle();

      expect(trip.status, TripStatus.arrived);
      expect(trip.route, isNull); // garis rute hilang
      expect(trip.position, dekatJamGadang); // titik biru tetap
      expect(trip.isTargetOf(jamGadang.id), isTrue);
      expect(trip.isHeadingTo(jamGadang.id), isFalse); // chip hilang
      expect(gps.isListening, isFalse);
    });

    test('sudah dekat saat mulai → langsung tiba, tanpa minta rute', () async {
      gps.start = dekatJamGadang;
      expect(await trip.start(jamGadang), isTrue);

      expect(trip.status, TripStatus.arrived);
      expect(osrm.requests, isEmpty);
      expect(gps.listenCount, 0);
    });

    test('Hentikan rute / Selesai → tidak ada perjalanan', () async {
      await trip.start(jamGadang);
      await settle();

      trip.stop();

      expect(trip.status, TripStatus.idle);
      expect(trip.target, isNull);
      expect(trip.position, isNull);
      expect(gps.isListening, isFalse);
    });

    test('rute ke lokasi lain menggantikan perjalanan lama', () async {
      await trip.start(jamGadang);
      await settle();

      await trip.start(perkantoran);
      await settle();

      expect(trip.target?.id, perkantoran.id);
      expect(trip.isHeadingTo(jamGadang.id), isFalse);
      expect(trip.isHeadingTo(perkantoran.id), isTrue);
      expect(gps.listenCount, 2);
    });

    test('rute dihitung ulang hanya jika ≥ 50 m DAN ≥ 30 detik', () async {
      await trip.start(jamGadang);
      await settle();
      expect(osrm.requests, hasLength(1));

      // Sudah 60 m, tapi baru 10 detik → belum
      now = now.add(const Duration(seconds: 10));
      gps.moveTo(northOf(padang, 60));
      await settle();
      expect(osrm.requests, hasLength(1));

      // Sudah 40 detik, tapi hanya 40 m dari titik awal rute → belum
      now = now.add(const Duration(seconds: 30));
      gps.moveTo(northOf(padang, 40));
      await settle();
      expect(osrm.requests, hasLength(1));

      // Sudah 40 detik dan 70 m → hitung ulang dari posisi baru
      final far = northOf(padang, 70);
      gps.moveTo(far);
      await settle();
      expect(osrm.requests, hasLength(2));
      expect(
        osrm.requests.last.path,
        contains('${far.longitude},${far.latitude}'),
      );
    });

    test('ditolak: lokasi tanpa koordinat', () async {
      expect(await trip.start(tanpaKoordinat), isFalse);
      expect(trip.status, TripStatus.idle);
    });

    test('izin lokasi ditolak → gagal dengan pesan khusus rute', () async {
      gps.permission = LocationPermission.denied;

      expect(await trip.start(jamGadang), isFalse);

      expect(trip.status, TripStatus.idle);
      expect(trip.startError?.code, LocationErrorCode.permissionDenied);
      expect(trip.startErrorMessage, contains('untuk melihat rute'));
      expect(osrm.requests, isEmpty);
    });

    test('GPS mati → gagal dengan pesan nyalakan GPS', () async {
      gps.serviceEnabled = false;

      expect(await trip.start(jamGadang), isFalse);

      expect(trip.startError?.code, LocationErrorCode.serviceDisabled);
      expect(trip.startErrorMessage, contains('Nyalakan GPS'));
    });

    test('aplikasi di latar belakang → GPS berhenti, lalu lanjut', () async {
      await trip.start(jamGadang);
      await settle();

      trip.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(gps.isListening, isFalse);
      expect(trip.status, TripStatus.enRoute); // perjalanan tetap ada

      trip.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(gps.isListening, isTrue);
      expect(gps.listenCount, 2);
    });

    test('lapak dibuka → perjalanan selesai otomatis', () async {
      final sessions = SessionViewModel(
        repository: SessionRepository(),
        expenseRepository: NoExpenses(),
        reminderService: QuietReminders(),
      );
      trip.dispose();
      trip = makeTrip(sessions: sessions);
      await trip.start(jamGadang);
      await settle();

      await sessions.openSession(
        jamGadang,
        DateTime.now().add(const Duration(hours: 4)),
      );

      expect(trip.status, TripStatus.idle);
      expect(gps.isListening, isFalse);
      // Selama lapak masih buka, rute tidak bisa dimulai
      expect(await trip.start(perkantoran), isFalse);
      sessions.dispose();
    });

    test('lokasi tujuan dihapus → perjalanan selesai', () async {
      final locations = LocationViewModel(
        repository: LocationRepository(
          initialLocations: [jamGadang, perkantoran],
        ),
      );
      await locations.loadLocations();
      trip.dispose();
      trip = makeTrip(locations: locations);
      await trip.start(jamGadang);
      await settle();

      // Lokasi lain dihapus: perjalanan tetap
      await locations.deleteLocation(perkantoran, hasSessionHistory: false);
      expect(trip.status, TripStatus.enRoute);

      await locations.deleteLocation(jamGadang, hasSessionHistory: false);
      expect(trip.status, TripStatus.idle);
      locations.dispose();
    });

    test(
      'koordinat tujuan diubah → rute dihitung ulang ke titik baru',
      () async {
        final baru = LatLng(-0.3200, 100.3800);
        final formGps = FakeGps(start: baru);
        final locations = LocationViewModel(
          repository: LocationRepository(initialLocations: [jamGadang]),
          locationService: LocationService(adapter: formGps),
        );
        await locations.loadLocations();
        trip.dispose();
        trip = makeTrip(locations: locations);
        await trip.start(jamGadang);
        await settle();
        expect(osrm.requests, hasLength(1));

        // Form Ubah Lokasi: ambil GPS baru lalu simpan
        locations.resetForm(editing: jamGadang);
        await locations.takeCurrentLocation();
        await locations.updateLocation(jamGadang, jamGadang.name, '');
        await settle();

        expect(trip.status, TripStatus.enRoute);
        expect(trip.target?.latitude, baru.latitude);
        expect(osrm.requests, hasLength(2));
        expect(
          osrm.requests.last.path,
          endsWith('${baru.longitude},${baru.latitude}'),
        );
        locations.dispose();
      },
    );
  });
}
