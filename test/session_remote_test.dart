import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/database/db_schema.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/remote_session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_session_cache.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/session_reminder_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';

/// Server palsu untuk endpoint sesi. Bentuk data dan aturannya sama dengan
/// backend (`src/modules/sesi_lokasi/sessions`): satu sesi aktif, lokasi
/// wajib punya koordinat, sesi selesai tidak bisa ditutup lagi.
class _FakeServer {
  bool online = true;
  final requests = <http.Request>[];

  /// id lokasi → nama. Lokasi 2 belum punya koordinat.
  final locations = {1: 'CFD Jam Gadang', 2: 'Area Perkantoran'};
  final withoutCoordinate = {2};

  final sessions = <Map<String, dynamic>>[
    {
      'id': 1,
      'locationId': 1,
      'locationName': 'CFD Jam Gadang',
      'openedAt': '2026-12-06T23:00:00.000Z',
      'plannedCloseAt': '2026-12-07T03:00:00.000Z',
      'closedAt': '2026-12-07T03:30:00.000Z',
      'status': 'selesai',
    },
    {
      'id': 2,
      'locationId': 2,
      'locationName': 'Area Perkantoran',
      'openedAt': '2026-12-08T04:00:00.000Z',
      'plannedCloseAt': '2026-12-08T07:00:00.000Z',
      'closedAt': null,
      'status': 'aktif',
    },
  ];
  int _nextId = 3;

  late final client = ApiClient(
    baseUrl: 'https://api.example.com/api/v1',
    httpClient: MockClient(_handle),
  );

  Map<String, dynamic>? get lastBody => requests.last.body.isEmpty
      ? null
      : jsonDecode(requests.last.body) as Map<String, dynamic>;

  List<String> get calls => [
    for (final r in requests) '${r.method} ${r.url.path.substring(8)}',
  ];

  Map<String, dynamic>? get _active {
    for (final s in sessions) {
      if (s['status'] == 'aktif') return s;
    }
    return null;
  }

  Future<http.Response> _handle(http.Request request) async {
    if (!online) throw http.ClientException('offline');
    requests.add(request);
    // [api, v1, sessions, id|active?, close?]
    final segments = request.url.pathSegments.sublist(3);
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;

    if (request.method == 'GET' && segments.isEmpty) {
      return _json(sessions, 200);
    }
    if (request.method == 'GET' && segments.first == 'active') {
      final active = _active;
      if (active == null) return _json(null, 200);
      return _json(
        Map.of(active)
          ..remove('closedAt')
          ..remove('status'),
        200,
      );
    }
    if (request.method == 'POST' && segments.isEmpty) {
      if (_active != null) {
        return _json({
          'message': 'Masih ada lapak yang buka. Tutup sesi itu dulu.',
        }, 409);
      }
      final locationId = body['locationId'] as int;
      if (withoutCoordinate.contains(locationId)) {
        return _json({
          'message': 'Tandai koordinat lokasi dulu sebelum membuka lapak',
        }, 422);
      }
      final created = {
        'id': _nextId++,
        'locationId': locationId,
        'locationName': locations[locationId],
        'openedAt': DateTime.now().toUtc().toIso8601String(),
        'plannedCloseAt': body['plannedCloseAt'],
        'closedAt': null,
        'status': 'aktif',
      };
      sessions.add(created);
      return _json(created, 201);
    }

    final session = sessions.firstWhere(
      (s) => s['id'] == int.parse(segments.first),
    );
    if (request.method == 'POST') {
      // /sessions/:id/close
      if (session['status'] != 'aktif') {
        return _json({'message': 'Sesi ini sudah ditutup'}, 409);
      }
      session
        ..['openedAt'] = body['openedAt'] ?? session['openedAt']
        ..['closedAt'] = body['closedAt']
        ..['status'] = 'selesai';
      return _json(session, 200);
    }
    // PUT /sessions/:id
    if (session['status'] == 'aktif' && body['closedAt'] != null) {
      return _json({
        'message': 'Data sesi tidak valid',
        'errors': {'closedAt': 'Sesi yang masih buka belum punya jam tutup'},
      }, 422);
    }
    session['openedAt'] = body['openedAt'];
    if (body['closedAt'] != null) session['closedAt'] = body['closedAt'];
    return _json(session, 200);
  }

  static http.Response _json(Object? body, int status) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

/// Mencatat apakah ViewModel mencatat biaya tetap sendiri (FR-08).
class _SpyExpenses implements PengeluaranRepository {
  int applyCalls = 0;

  @override
  Future<List<Expense>> applyLocationFixedCostsToSession({
    required String sessionId,
    required String locationId,
  }) async {
    applyCalls++;
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _QuietReminders implements SessionReminderService {
  @override
  Future<void> scheduleCloseReminder(SalesSession s, String name) async {}

  @override
  Future<void> cancelCloseReminder(String sessionId) async {}
}

void main() {
  late _FakeServer server;
  late SqliteSessionCache cache;
  late RemoteSessionRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    await DbHelper.instance.openInMemoryForTest(databaseFactoryFfi);
    server = _FakeServer();
    cache = SqliteSessionCache(dbHelper: DbHelper.instance);
    repository = RemoteSessionRepository(server.client, cache: cache);
  });

  tearDown(() => DbHelper.instance.closeAndReset());

  Future<List<Map<String, Object?>>> cachedRows() async {
    final db = await DbHelper.instance.database;
    return db.query(DbTables.salesSessions, orderBy: 'id');
  }

  // ── Memilih versi lokal / server ──
  test('auto: tanpa server = versi lokal, dengan server = versi server', () {
    final demo = SalesSession(
      id: 'demo',
      locationId: 'demo-cfd',
      openTime: DateTime(2026, 12, 7, 6),
      plannedCloseTime: DateTime(2026, 12, 7, 10),
    );
    final local = SessionRepository.auto(initialSessions: [demo]);
    expect(local.isRemote, isFalse);
    expect(local.activeSession?.id, 'demo');

    final remote = SessionRepository.auto(api: server.client);
    expect(remote, isA<RemoteSessionRepository>());
    expect(remote.isRemote, isTrue);
    expect(remote.activeSession, isNull, reason: 'data contoh tidak dipakai');
  });

  // ── Membaca ──
  group('fetchAll', () {
    test('JSON server → SalesSession (id String, jam lokal)', () async {
      final sessions = await repository.fetchAll();

      expect(sessions.map((s) => s.id), ['2', '1'], reason: 'terbaru dulu');
      final done = sessions.last;
      expect(done.locationId, '1');
      expect(done.openTime, DateTime.utc(2026, 12, 6, 23).toLocal());
      expect(done.closeTime, DateTime.utc(2026, 12, 7, 3, 30).toLocal());
      expect(done.isActive, isFalse);

      // Getter sinkron untuk modul lain ikut terisi
      expect(repository.activeSession?.id, '2');
      expect(repository.closedSessions.map((s) => s.id), ['1']);
    });

    test('hasilnya disimpan ke SQLite, termasuk lokasi pengganti', () async {
      await repository.fetchAll();

      final rows = await cachedRows();
      expect(rows.map((r) => r['status']), ['selesai', 'aktif']);
      expect(rows.first['closed_at'], '2026-12-07T03:30:00.000Z');

      final db = await DbHelper.instance.database;
      final locations = await db.query(DbTables.locations, orderBy: 'id');
      expect(locations.map((l) => l['name']), [
        'CFD Jam Gadang',
        'Area Perkantoran',
      ]);
    });

    test('internet putus → riwayat dibaca dari SQLite', () async {
      await repository.fetchAll();

      server.online = false;
      final offline = RemoteSessionRepository(server.client, cache: cache);
      final sessions = await offline.fetchAll();

      expect(sessions.map((s) => s.id), ['2', '1']);
      expect(offline.activeSession?.id, '2');
      expect(sessions.last.closeTime, isNotNull);
    });

    test('internet putus dan cache kosong → pesan error', () async {
      server.online = false;

      await expectLater(
        repository.fetchAll(),
        throwsA(
          isA<SessionException>().having(
            (e) => e.message,
            'message',
            contains('Tidak dapat terhubung'),
          ),
        ),
      );
    });
  });

  group('fetchActive', () {
    test('sesi aktif dari GET /sessions/active', () async {
      final active = await repository.fetchActive();

      expect(active?.id, '2');
      expect(active?.isActive, isTrue);
      expect(repository.activeSession?.id, '2');
    });

    test('sesi ditutup dari perangkat lain → daftar disamakan', () async {
      await repository.fetchAll();
      server.sessions[1]
        ..['closedAt'] = '2026-12-08T06:00:00.000Z'
        ..['status'] = 'selesai';

      final active = await repository.fetchActive();

      expect(active, isNull);
      expect(repository.activeSession, isNull);
      expect(server.calls.last, 'GET sessions');
    });

    test('internet putus → sesi aktif dari cache', () async {
      await repository.fetchAll();
      server.online = false;

      final offline = RemoteSessionRepository(server.client, cache: cache);
      expect((await offline.fetchActive())?.id, '2');
    });
  });

  // ── Buka lapak ──
  group('open', () {
    setUp(() {
      // Tutup dulu sesi aktif bawaan server palsu
      server.sessions[1]
        ..['closedAt'] = '2026-12-08T06:00:00.000Z'
        ..['status'] = 'selesai';
    });

    test('POST /sessions dengan locationId angka & jam ISO UTC', () async {
      final planned = DateTime.now().add(const Duration(hours: 3));

      final session = await repository.open(
        locationId: '1',
        plannedCloseTime: planned,
      );

      expect(server.calls.last, 'POST sessions');
      expect(server.lastBody, {
        'locationId': 1,
        'plannedCloseAt': planned.toUtc().toIso8601String(),
      });
      expect(session.id, '3');
      expect(session.isActive, isTrue);
      expect(repository.activeSession?.id, '3');

      final rows = await cachedRows();
      expect(rows.single['status'], 'aktif');
    });

    test('server menolak (masih ada sesi aktif) → pesan server', () async {
      server.sessions[1]['status'] = 'aktif';

      await expectLater(
        repository.open(
          locationId: '1',
          plannedCloseTime: DateTime.now().add(const Duration(hours: 1)),
        ),
        throwsA(
          isA<SessionException>().having(
            (e) => e.message,
            'message',
            'Masih ada lapak yang buka. Tutup sesi itu dulu.',
          ),
        ),
      );
    });

    test('lokasi tanpa koordinat → 422 dari server', () async {
      await expectLater(
        repository.open(
          locationId: '2',
          plannedCloseTime: DateTime.now().add(const Duration(hours: 1)),
        ),
        throwsA(
          isA<SessionException>().having(
            (e) => e.message,
            'message',
            contains('koordinat'),
          ),
        ),
      );
    });

    test('id lokasi contoh (bukan angka) → tidak dikirim', () async {
      await expectLater(
        repository.open(
          locationId: 'demo-cfd',
          plannedCloseTime: DateTime.now().add(const Duration(hours: 1)),
        ),
        throwsA(isA<SessionException>()),
      );
      expect(server.requests, isEmpty);
    });
  });

  // ── Tutup lapak & koreksi jam ──
  group('close & correctTimes', () {
    test('tutup tanpa koreksi → hanya closedAt yang dikirim', () async {
      await repository.fetchAll();
      final closeTime = DateTime.now();

      final closed = await repository.close('2', closeTime);

      expect(server.calls.last, 'POST sessions/2/close');
      expect(server.lastBody, {
        'closedAt': closeTime.toUtc().toIso8601String(),
      });
      expect(closed.isActive, isFalse);
      expect(repository.activeSession, isNull);

      final row = (await cachedRows()).last;
      expect(row['status'], 'selesai');
      expect(row['closed_at'], closeTime.toUtc().toIso8601String());
    });

    test('tutup dengan jam buka dikoreksi → satu request saja', () async {
      final openTime = DateTime.utc(2026, 12, 8, 3, 30);
      final closeTime = DateTime.utc(2026, 12, 8, 6, 45);

      final closed = await repository.close('2', closeTime, openTime: openTime);

      expect(server.calls, ['POST sessions/2/close']);
      expect(server.lastBody, {
        'openedAt': '2026-12-08T03:30:00.000Z',
        'closedAt': '2026-12-08T06:45:00.000Z',
      });
      expect(closed.openTime, openTime.toLocal());
    });

    test('tutup sesi yang sudah selesai → 409 jadi pesan', () async {
      await expectLater(
        repository.close('1', DateTime.now()),
        throwsA(
          isA<SessionException>().having(
            (e) => e.message,
            'message',
            'Sesi ini sudah ditutup',
          ),
        ),
      );
    });

    test('koreksi jam → PUT /sessions/:id', () async {
      final fixed = await repository.correctTimes(
        '1',
        openTime: DateTime.utc(2026, 12, 6, 22, 30),
        closeTime: DateTime.utc(2026, 12, 7, 3),
      );

      expect(server.calls.last, 'PUT sessions/1');
      expect(server.lastBody, {
        'openedAt': '2026-12-06T22:30:00.000Z',
        'closedAt': '2026-12-07T03:00:00.000Z',
      });
      expect(fixed.closeTime, DateTime.utc(2026, 12, 7, 3).toLocal());
    });

    test('422 dengan errors → pesan kolom pertama', () async {
      await expectLater(
        repository.correctTimes(
          '2',
          openTime: DateTime.utc(2026, 12, 8, 4),
          closeTime: DateTime.utc(2026, 12, 8, 5),
        ),
        throwsA(
          isA<SessionException>().having(
            (e) => e.message,
            'message',
            'Sesi yang masih buka belum punya jam tutup',
          ),
        ),
      );
    });
  });

  // ── Cache tidak merusak data modul lain ──
  group('cache SQLite', () {
    test('kolom notifikasi Modul 2/3 tidak ditimpa', () async {
      await repository.fetchAll();
      final db = await DbHelper.instance.database;
      await db.update(DbTables.salesSessions, {
        'limit_notified': 1,
        'break_even_notified': 1,
      });

      await repository.fetchAll();

      final rows = await cachedRows();
      expect(rows.map((r) => r['limit_notified']), [1, 1]);
      expect(rows.map((r) => r['break_even_notified']), [1, 1]);
    });

    test('sesi aktif usang dari cache lain ditandai selesai', () async {
      // Cache Modul 2 pernah menyimpan sesi 9 sebagai aktif
      final db = await DbHelper.instance.database;
      await db.insert(DbTables.users, {
        'id': 1,
        'display_name': 'Pengguna Lokal',
        'phone': 'cache-1',
        'pin_hash': '',
      });
      await db.insert(DbTables.locations, {
        'id': 1,
        'user_id': 1,
        'name': 'CFD Jam Gadang',
      });
      await db.insert(DbTables.salesSessions, {
        'id': 9,
        'user_id': 1,
        'location_id': 1,
        'opened_at': '2026-12-01T00:00:00.000Z',
        'planned_close_at': '2026-12-01T04:00:00.000Z',
        'status': 'aktif',
      });

      await repository.fetchAll(); // server: sesi 2 yang aktif

      final rows = await cachedRows();
      expect(rows.map((r) => (r['id'], r['status'])), [
        (1, 'selesai'),
        (2, 'aktif'),
        (9, 'selesai'),
      ], reason: 'baris tidak dihapus, hanya satu yang aktif');

      // Baris selesai tanpa jam tutup tidak terbaca sebagai sesi aktif
      final cached = await cache.readAll();
      expect(cached.where((s) => s.isActive).map((s) => s.id), ['2']);
    });
  });

  // ── ViewModel memakai versi server ──
  group('SessionViewModel + server', () {
    late _SpyExpenses expenses;
    late SessionViewModel vm;

    setUp(() {
      expenses = _SpyExpenses();
      vm = SessionViewModel(
        repository: repository,
        expenseRepository: expenses,
        reminderService: _QuietReminders(),
      );
    });

    test('buka lapak: biaya tetap tidak dicatat dua kali', () async {
      server.sessions[1]['status'] = 'selesai';
      server.sessions[1]['closedAt'] = '2026-12-08T06:00:00.000Z';
      const location = Location(
        id: '1',
        name: 'CFD Jam Gadang',
        latitude: -0.3051,
        longitude: 100.3692,
      );

      final opened = await vm.openSession(
        location,
        DateTime.now().add(const Duration(hours: 2)),
      );

      expect(opened, isNotNull, reason: vm.saveError);
      expect(expenses.applyCalls, 0, reason: 'server sudah mencatatnya');
      expect(vm.activeSession?.id, opened!.id);
    });

    test('tutup lapak dengan jam buka diubah → satu kali simpan', () async {
      await vm.loadSessions();
      final active = vm.activeSession!;
      final openTime = active.openTime.subtract(const Duration(minutes: 30));
      server.requests.clear();

      final closed = await vm.closeSession(
        active,
        openTime: openTime,
        closeTime: DateTime.now(),
      );

      expect(closed, isNotNull, reason: vm.saveError);
      expect(server.calls, ['POST sessions/2/close', 'GET sessions']);
      expect(vm.activeSession, isNull);
    });

    test('pesan server tampil di saveError', () async {
      await vm.loadSessions();

      final closed = await vm.closeSession(
        vm.sessions.last, // sesi 1, sudah selesai
        openTime: vm.sessions.last.openTime,
        closeTime: DateTime.now(),
      );

      expect(closed, isNull);
      expect(vm.saveError, 'Sesi ini sudah ditutup');
    });
  });
}
