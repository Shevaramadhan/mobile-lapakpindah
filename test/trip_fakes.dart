// Alat bantu test rute ke lokasi (FR-04): GPS palsu & server OSRM palsu.
// Bukan file test (tidak berakhiran _test.dart), dipakai oleh
// trip_test.dart dan location_maps_test.dart.

import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/route_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/session_reminder_service.dart';

// ── Titik-titik contoh ──

/// Lapak di Jam Gadang, Bukittinggi.
const jamGadang = Location(
  id: 'loc-a',
  name: 'CFD Jam Gadang',
  note: 'Dekat pintu masuk',
  latitude: -0.3051,
  longitude: 100.3694,
);

/// Lokasi lain yang juga punya koordinat.
const perkantoran = Location(
  id: 'loc-b',
  name: 'Area Perkantoran',
  latitude: -0.3100,
  longitude: 100.3700,
);

/// Lokasi tanpa koordinat.
const tanpaKoordinat = Location(id: 'loc-c', name: 'Pasar Raya');

/// Jauh dari lapak (Padang).
final padang = LatLng(-0.9471, 100.4172);

/// ±30 m dari lapak Jam Gadang: di dalam lingkaran 60 m → sudah tiba.
final dekatJamGadang = LatLng(-0.30483, 100.3694);

/// Titik [meters] ke utara dari [from] (1° lintang ≈ 111.320 m).
LatLng northOf(LatLng from, double meters) =>
    LatLng(from.latitude + meters / 111320, from.longitude);

// ── GPS palsu ──

/// GPS palsu: posisi awal [start], lalu posisi baru dikirim lewat [moveTo].
class FakeGps implements GeolocatorAdapter {
  FakeGps({
    LatLng? start,
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
  }) : start = start ?? padang;

  LatLng start;
  bool serviceEnabled;
  LocationPermission permission;

  StreamController<Position>? _stream;

  /// Berapa kali GPS dipantau (getPositionStream).
  int listenCount = 0;

  /// true jika GPS sedang dipantau (belum dibatalkan).
  bool get isListening => _stream?.hasListener ?? false;

  /// Kirim posisi baru ke aplikasi (seolah pengguna bergerak).
  void moveTo(LatLng point) => _stream?.add(_position(point));

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position> getCurrentPosition(LocationSettings settings) async =>
      _position(start);

  @override
  Stream<Position> getPositionStream(LocationSettings settings) {
    listenCount++;
    // Stream biasa: posisi yang dikirim sebelum didengar tetap tersimpan
    _stream = StreamController<Position>();
    return _stream!.stream;
  }

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;

  static Position _position(LatLng p) => Position(
    latitude: p.latitude,
    longitude: p.longitude,
    timestamp: DateTime.utc(2026, 12, 13),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

// ── Server OSRM palsu ──

/// Server rute palsu: menjawab rute 3,2 km · 9 menit, atau gagal jika
/// [fail] = true.
class FakeOsrm {
  FakeOsrm({this.fail = false, this.delay = Duration.zero});

  bool fail;

  /// Lama server menjawab (untuk melihat "Menghitung rute…").
  Duration delay;
  final requests = <Uri>[];

  RouteService get service => RouteService(client: client);

  http.Client get client => MockClient((request) async {
    requests.add(request.url);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fail) return http.Response('server sibuk', 503);
    return http.Response(jsonEncode(osrmBody()), 200);
  });

  /// Contoh jawaban OSRM (koordinat: bujur, lintang).
  static Map<String, dynamic> osrmBody() => {
    'code': 'Ok',
    'routes': [
      {
        'geometry': {
          'type': 'LineString',
          'coordinates': [
            [100.4172, -0.9471],
            [100.3900, -0.6000],
            [100.3694, -0.3051],
          ],
        },
        'distance': 3240.0,
        'duration': 540.0,
      },
    ],
  };
}

// ── Modul lain yang dipakai SessionViewModel ──

/// Pengeluaran palsu: tidak mencatat biaya tetap.
class NoExpenses implements PengeluaranRepository {
  @override
  Future<List<Expense>> applyLocationFixedCostsToSession({
    required String sessionId,
    required String locationId,
  }) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Pengingat palsu: tidak menjadwalkan notifikasi.
class QuietReminders implements SessionReminderService {
  @override
  Future<void> scheduleCloseReminder(SalesSession s, String name) async {}

  @override
  Future<void> cancelCloseReminder(String sessionId) async {}
}

/// Menunggu semua pekerjaan async kecil selesai (GPS & rute palsu).
Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
