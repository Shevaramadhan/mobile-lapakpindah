import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/maps_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_detail_screen.dart';

const _withCoordinate = Location(
  id: 'loc-a',
  name: 'CFD Jam Gadang',
  note: 'Dekat pintu masuk',
  latitude: -0.3051,
  longitude: 100.3694,
);
const _withoutCoordinate = Location(id: 'loc-b', name: 'Area Perkantoran');

/// Google Maps palsu: mencatat link yang dibuka.
class _FakeMaps {
  _FakeMaps({this.canOpen = true});
  final bool canOpen;
  final opened = <Uri>[];

  MapsService get service => MapsService(
    openUrl: (uri) async {
      opened.add(uri);
      return canOpen;
    },
  );
}

Future<void> _pumpDetail(
  WidgetTester tester,
  Location location,
  _FakeMaps maps,
) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => LocationViewModel(
            repository: LocationRepository(initialLocations: [location]),
            mapsService: maps.service,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => SessionViewModel(repository: SessionRepository()),
        ),
      ],
      child: MaterialApp(home: LocationDetailScreen(location: location)),
    ),
  );
  await tester.pump();
}

void main() {
  // ── Link Google Maps ──
  group('MapsService', () {
    test('link rute memakai koordinat lokasi', () {
      expect(
        MapsService.directionsUri(-0.3051, 100.3694).toString(),
        'https://www.google.com/maps/dir/?api=1&destination=-0.3051%2C100.3694',
      );
    });

    test('tanpa koordinat: rute tidak dibuka', () async {
      final maps = _FakeMaps();
      expect(await maps.service.openDirections(_withoutCoordinate), isFalse);
      expect(maps.opened, isEmpty);
    });
  });

  // ── Tombol di Detail Lokasi ──
  testWidgets('tombol Rute membuka link petunjuk arah', (tester) async {
    final maps = _FakeMaps();
    await _pumpDetail(tester, _withCoordinate, maps);

    await tester.tap(find.text('Rute ke lokasi'));
    await tester.pump();

    expect(maps.opened.single.path, '/maps/dir/');
    expect(find.textContaining('tidak dapat dibuka'), findsNothing);
  });

  testWidgets('Google Maps gagal dibuka → pesan ramah', (tester) async {
    final maps = _FakeMaps(canOpen: false);
    await _pumpDetail(tester, _withCoordinate, maps);

    await tester.tap(find.text('Rute ke lokasi'));
    await tester.pump();

    expect(
      find.textContaining('Google Maps tidak dapat dibuka'),
      findsOneWidget,
    );
  });

  testWidgets('tanpa koordinat: tombol Rute nonaktif', (tester) async {
    final maps = _FakeMaps();
    await _pumpDetail(tester, _withoutCoordinate, maps);

    final route = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Rute ke lokasi'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(route.onPressed, isNull);
    expect(find.text('Bagikan'), findsNothing); // Out of Scope PRD v2
    expect(find.textContaining('Tandai koordinat lewat GPS'), findsOneWidget);
  });
}
