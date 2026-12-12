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

/// Google Maps & lembar Bagikan palsu: mencatat apa yang dikirim.
class _FakeMaps {
  _FakeMaps({this.canOpen = true});
  final bool canOpen;
  final opened = <Uri>[];
  final shared = <String>[];

  MapsService get service => MapsService(
    openUrl: (uri) async {
      opened.add(uri);
      return canOpen;
    },
    shareText: (text, subject) async => shared.add(text),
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
    test('link rute & link titik lokasi memakai koordinat', () {
      expect(
        MapsService.directionsUri(-0.3051, 100.3694).toString(),
        'https://www.google.com/maps/dir/?api=1&destination=-0.3051%2C100.3694',
      );
      expect(
        MapsService.placeUri(-0.3051, 100.3694).toString(),
        'https://www.google.com/maps/search/?api=1&query=-0.3051%2C100.3694',
      );
    });

    test('teks bagikan berisi nama, catatan, dan link', () {
      final text = MapsService.shareMessage(_withCoordinate);
      expect(text, contains('Lokasi lapak: CFD Jam Gadang'));
      expect(text, contains('Dekat pintu masuk'));
      expect(text, contains('https://www.google.com/maps/search/'));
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

    await tester.tap(find.text('Rute'));
    await tester.pump();

    expect(maps.opened.single.path, '/maps/dir/');
    expect(find.textContaining('tidak dapat dibuka'), findsNothing);
  });

  testWidgets('Google Maps gagal dibuka → pesan ramah', (tester) async {
    final maps = _FakeMaps(canOpen: false);
    await _pumpDetail(tester, _withCoordinate, maps);

    await tester.tap(find.text('Rute'));
    await tester.pump();

    expect(
      find.textContaining('Google Maps tidak dapat dibuka'),
      findsOneWidget,
    );
  });

  testWidgets('tombol Bagikan mengirim link lokasi', (tester) async {
    final maps = _FakeMaps();
    await _pumpDetail(tester, _withCoordinate, maps);

    await tester.tap(find.text('Bagikan'));
    await tester.pump();

    expect(maps.shared.single, contains('CFD Jam Gadang'));
  });

  testWidgets('tanpa koordinat: Rute & Bagikan nonaktif', (tester) async {
    final maps = _FakeMaps();
    await _pumpDetail(tester, _withoutCoordinate, maps);

    final route = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Rute'), matching: find.byType(FilledButton)),
    );
    final share = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Bagikan'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(route.onPressed, isNull);
    expect(share.onPressed, isNull);
    expect(find.textContaining('Tandai koordinat lewat GPS'), findsOneWidget);
  });
}
