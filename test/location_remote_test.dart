import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/database/db_schema.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/remote_location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_location_cache.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';

/// Server palsu untuk endpoint lokasi (bentuk data sama dengan kontrak API).
class _FakeServer {
  bool online = true;
  final requests = <http.Request>[];
  final locations = <Map<String, dynamic>>[
    {
      'id': 1,
      'name': 'CFD Jam Gadang',
      'note': 'Ramai Minggu pagi',
      'latitude': -0.3051,
      'longitude': 100.3692,
    },
    {
      'id': 2,
      'name': 'Area Perkantoran',
      'note': null,
      'latitude': null,
      'longitude': null,
    },
  ];

  /// Lokasi yang sudah punya sesi di server (hapus → 409).
  final usedIds = <int>{1};
  int _nextId = 3;

  late final client = ApiClient(
    baseUrl: 'https://api.example.com/api/v1',
    httpClient: MockClient(_handle),
  );

  Map<String, dynamic>? get lastBody => requests.last.body.isEmpty
      ? null
      : jsonDecode(requests.last.body) as Map<String, dynamic>;

  Future<http.Response> _handle(http.Request request) async {
    if (!online) throw http.ClientException('offline');
    requests.add(request);
    final segments = request.url.pathSegments; // [api, v1, locations, id?]
    final id = segments.length > 3 ? int.parse(segments[3]) : null;

    switch (request.method) {
      case 'GET':
        return _json(locations, 200);
      case 'POST':
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if ((body['name'] as String).length > 100) {
          return _json({
            'message': 'Data lokasi tidak valid',
            'errors': {'name': 'Nama lokasi maksimal 100 karakter'},
          }, 422);
        }
        final created = {'id': _nextId++, ...body};
        locations.add(created);
        return _json(created, 201);
      case 'PUT':
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final index = locations.indexWhere((l) => l['id'] == id);
        locations[index] = {'id': id, ...body};
        return _json(locations[index], 200);
      case 'DELETE':
        if (usedIds.contains(id)) {
          return _json({'message': 'Data masih dipakai'}, 409);
        }
        locations.removeWhere((l) => l['id'] == id);
        return http.Response('', 204);
    }
    return _json({'message': 'tidak ditemukan'}, 404);
  }

  static http.Response _json(Object body, int status) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

void main() {
  late _FakeServer server;
  late SqliteLocationCache cache;
  late RemoteLocationRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    await DbHelper.instance.openInMemoryForTest(databaseFactoryFfi);
    server = _FakeServer();
    cache = SqliteLocationCache(dbHelper: DbHelper.instance);
    repository = RemoteLocationRepository(server.client, cache: cache);
  });

  tearDown(() => DbHelper.instance.closeAndReset());

  // ── Memilih versi lokal / server ──
  test('auto: tanpa server = versi lokal, dengan server = versi server', () {
    final local = LocationRepository.auto(
      initialLocations: const [Location(id: 'demo', name: 'Contoh')],
    );
    expect(local.isRemote, isFalse);
    expect(local.findById('demo')?.name, 'Contoh');

    final remote = LocationRepository.auto(api: server.client);
    expect(remote, isA<RemoteLocationRepository>());
    expect(remote.isRemote, isTrue);
  });

  // ── Read ──
  test(
    'fetchAll membaca server, id angka menjadi teks, dan mengisi cache',
    () async {
      final locations = await repository.fetchAll();

      expect(locations.map((l) => l.id), ['1', '2']);
      expect(locations.first.latitude, -0.3051);
      expect(locations.last.hasCoordinate, isFalse);
      expect(repository.findById('1')?.name, 'CFD Jam Gadang');
      expect(repository.isNameTaken('area perkantoran'), isTrue);

      final cached = await cache.readAll();
      expect(cached.map((l) => l.name), ['Area Perkantoran', 'CFD Jam Gadang']);
    },
  );

  test('internet putus: daftar dibaca dari cache SQLite', () async {
    await repository.fetchAll(); // cache terisi saat online
    server.online = false;

    final offline = await repository.fetchAll();
    expect(offline.map((l) => l.name), ['Area Perkantoran', 'CFD Jam Gadang']);
    expect(repository.findById('1'), isNotNull);
  });

  test('internet putus dan cache kosong: pesan koneksi', () async {
    server.online = false;
    expect(
      repository.fetchAll(),
      throwsA(
        isA<LocationException>().having(
          (e) => e.message,
          'message',
          contains('koneksi internet'),
        ),
      ),
    );
  });

  // ── Create ──
  test('add mengirim semua kolom dan menyimpan hasil server', () async {
    await repository.fetchAll();
    final saved = await repository.add(
      name: '  Taman Kota ',
      note: '   ',
      latitude: -0.95,
      longitude: 100.35,
    );

    expect(server.requests.last.method, 'POST');
    expect(server.lastBody, {
      'name': 'Taman Kota',
      'note': null,
      'latitude': -0.95,
      'longitude': 100.35,
    });
    expect(saved.id, '3');
    expect(repository.isNameTaken('taman kota'), isTrue);
    expect((await cache.readAll()).any((l) => l.id == '3'), isTrue);
  });

  test('add nama ganda ditolak tanpa menghubungi server', () async {
    await repository.fetchAll();
    final before = server.requests.length;

    expect(
      () => repository.add(name: 'cfd jam gadang'),
      throwsA(isA<LocationException>()),
    );
    expect(server.requests.length, before);
  });

  test('add ditolak server (422): pesan kolom ditampilkan', () async {
    await expectLater(
      repository.add(name: 'x' * 101),
      throwsA(
        isA<LocationException>().having(
          (e) => e.message,
          'message',
          'Nama lokasi maksimal 100 karakter',
        ),
      ),
    );
  });

  // ── Update ──
  test('update mengirim PUT lengkap, termasuk koordinat kosong', () async {
    await repository.fetchAll();
    final saved = await repository.update(
      '1',
      name: 'CFD Jam Gadang',
      note: 'Pindah ke sisi barat',
    );

    expect(server.requests.last.method, 'PUT');
    expect(server.requests.last.url.path, '/api/v1/locations/1');
    expect(server.lastBody, {
      'name': 'CFD Jam Gadang',
      'note': 'Pindah ke sisi barat',
      'latitude': null,
      'longitude': null,
    });
    expect(saved.id, '1');
    expect(repository.findById('1')?.note, 'Pindah ke sisi barat');
  });

  // ── Delete ──
  test('delete berhasil: hilang dari memori dan cache', () async {
    await repository.fetchAll();
    await repository.delete('2');

    expect(server.requests.last.method, 'DELETE');
    expect(repository.findById('2'), isNull);
    expect((await cache.readAll()).any((l) => l.id == '2'), isFalse);
  });

  test(
    'delete lokasi yang punya sesi (409): ViewModel memberi alasan',
    () async {
      final vm = LocationViewModel(repository: repository);
      await vm.loadLocations();
      final cfd = vm.findById('1')!;

      final deleted = await vm.deleteLocation(cfd, hasSessionHistory: false);

      expect(deleted, isFalse);
      expect(vm.deleteError, LocationViewModel.cannotDeleteMessage(cfd));
      expect(vm.findById('1'), isNotNull);
    },
  );

  // ── Cache tidak merusak data cache modul lain ──
  test('sinkron cache tidak menghapus target laba Modul 4', () async {
    await repository.fetchAll();
    final db = await DbHelper.instance.database;
    await db.insert(DbTables.profitTargets, {
      'location_id': 1,
      'amount': 500000,
    });

    // Sinkron ulang (lokasi 1 berubah nama) → target tetap ada
    server.locations[0]['name'] = 'CFD Jam Gadang Baru';
    await repository.fetchAll();

    final targets = await db.query(DbTables.profitTargets);
    expect(targets, hasLength(1));
    expect((await cache.readAll()).first.name, 'Area Perkantoran');
    expect(
      (await cache.readAll()).any((l) => l.name == 'CFD Jam Gadang Baru'),
      isTrue,
    );
  });

  // ── ViewModel memakai versi server tanpa perubahan ──
  test('ViewModel: muat dan tambah lokasi lewat server', () async {
    final vm = LocationViewModel(repository: repository);
    await vm.loadLocations();
    expect(vm.status, ViewStatus.success);
    expect(vm.locations, hasLength(2));

    final saved = await vm.addLocation('Pasar Pagi', 'Dekat masjid');
    expect(saved?.id, '3');
    expect(vm.saveError, isNull);
    expect(vm.locations.map((l) => l.name), contains('Pasar Pagi'));
  });
}
