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

const jamGadang = Location(
  id: 'loc-a',
  name: 'CFD Jam Gadang',
  note: 'Dekat pintu masuk',
  latitude: -0.3051,
  longitude: 100.3694,
);

const perkantoran = Location(
  id: 'loc-b',
  name: 'Area Perkantoran',
  latitude: -0.3100,
  longitude: 100.3700,
);

const tanpaKoordinat = Location(id: 'loc-c', name: 'Pasar Raya');

final padang = LatLng(-0.9471, 100.4172);

final dekatJamGadang = LatLng(-0.30483, 100.3694);

LatLng northOf(LatLng from, double meters) =>
    LatLng(from.latitude + meters / 111320, from.longitude);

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

  int listenCount = 0;

  bool get isListening => _stream?.hasListener ?? false;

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

class FakeOsrm {
  FakeOsrm({this.fail = false, this.delay = Duration.zero});

  bool fail;

  Duration delay;
  final requests = <Uri>[];

  RouteService get service => RouteService(client: client);

  http.Client get client => MockClient((request) async {
    requests.add(request.url);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fail) return http.Response('server sibuk', 503);
    return http.Response(jsonEncode(osrmBody()), 200);
  });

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

class NoExpenses implements PengeluaranRepository {
  @override
  Future<List<Expense>> applyLocationFixedCostsToSession({
    required String sessionId,
    required String locationId,
  }) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class QuietReminders implements SessionReminderService {
  @override
  Future<void> scheduleCloseReminder(SalesSession s, String name) async {}

  @override
  Future<void> cancelCloseReminder(String sessionId) async {}
}

Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
