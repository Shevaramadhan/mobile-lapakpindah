import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_series.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/remote_evaluation_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/remote_profit_target_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/sqlite_profit_target_cache.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/view_models/evaluation_view_model.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/view_models/profit_target_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    await DbHelper.instance.closeAndReset();
  });

  test(
    'RemoteEvaluationRepository memetakan locations, ranking, trend, dan report sesuai kontrak',
    () async {
      final seenUris = <Uri>[];
      final client = ApiClient(
        baseUrl: 'https://api.example.com/api/v1',
        httpClient: MockClient((request) async {
          seenUris.add(request.url);
          if (request.url.path.endsWith('/locations')) {
            return http.Response(
              jsonEncode([
                {'id': 1, 'name': 'CFD Jam Gadang', 'note': 'Ramai'},
                {'id': 2, 'name': 'Area Perkantoran', 'note': null},
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/evaluation/ranking')) {
            return http.Response(
              jsonEncode([
                {
                  'locationId': 2,
                  'locationName': 'Area Perkantoran',
                  'sessionCount': 1,
                  'totalSales': 50000,
                  'totalExpense': 15000,
                  'profit': 35000,
                  'averageProfitPerSession': 35000,
                },
                {
                  'locationId': 1,
                  'locationName': 'CFD Jam Gadang',
                  'sessionCount': 0,
                  'totalSales': 0,
                  'totalExpense': 0,
                  'profit': 0,
                  'averageProfitPerSession': 0,
                },
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/evaluation/trend')) {
            return http.Response(
              jsonEncode([
                {'periodStart': '2026-11-23', 'profit': 35000},
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/evaluation/report')) {
            return http.Response(
              jsonEncode({
                'from': '2026-11-01',
                'to': '2026-11-30',
                'ranking': [
                  {
                    'locationId': 2,
                    'locationName': 'Area Perkantoran',
                    'sessionCount': 1,
                    'totalSales': 50000,
                    'totalExpense': 15000,
                    'profit': 35000,
                    'averageProfitPerSession': 35000,
                  },
                ],
                'totalSales': 50000,
                'totalExpense': 15000,
                'totalProfit': 35000,
              }),
              200,
            );
          }
          return http.Response('{"message":"Not found"}', 404);
        }),
      );

      final repo = RemoteEvaluationRepository(client);
      final locations = await repo.fetchLocations();
      expect(locations, hasLength(2));
      expect(locations.first.id, '1');

      final ranking = await repo.fetchRanking(
        locations: locations,
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 12, 1),
      );
      expect(ranking, hasLength(2));
      expect(ranking.first.locationName, 'Area Perkantoran');
      expect(ranking.first.averageProfitPerSession, 35000);
      expect(ranking.last.hasSessions, isFalse);

      final trend = await repo.fetchTrend(
        locationId: '2',
        grouping: TrendGrouping.weekly,
      );
      expect(trend.single.profit, 35000);
      expect(trend.single.date, DateTime(2026, 11, 23));

      final report = await repo.fetchReport(locations: locations);
      expect(report.totalProfit, 35000);

      // Cek query parameters sesuai kontrak API.
      expect(seenUris[1].queryParameters['from'], '2026-11-01');
      expect(seenUris[1].queryParameters['to'], '2026-11-30');
      expect(seenUris[2].queryParameters['locationId'], '2');
      expect(seenUris[2].queryParameters['period'], 'weekly');
    },
  );

  test(
    'RemoteProfitTargetRepository CRUD ke server + fallback cache SQLite saat offline',
    () async {
      await DbHelper.instance.openInMemoryForTest(databaseFactoryFfi);
      final cache = SqliteProfitTargetCache(dbHelper: DbHelper.instance);
      var offline = false;
      final serverTargets = <Map<String, dynamic>>[
        {
          'id': 1,
          'locationId': 1,
          'locationName': 'CFD Jam Gadang',
          'amount': 100000,
          'lastSessionProfit': 14000,
          'achieved': false,
        },
      ];

      final client = ApiClient(
        baseUrl: 'https://api.example.com/api/v1',
        httpClient: MockClient((request) async {
          if (offline) throw http.ClientException('Offline');

          if (request.method == 'GET' &&
              request.url.path.endsWith('/profit-targets')) {
            return http.Response(jsonEncode(serverTargets), 200);
          }
          if (request.method == 'POST' &&
              request.url.path.endsWith('/profit-targets')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = {
              'id': 2,
              'locationId': body['locationId'],
              'locationName': 'Area Perkantoran',
              'amount': body['amount'],
              'lastSessionProfit': 35000,
              'achieved': false,
            };
            serverTargets.add(created);
            return http.Response(jsonEncode(created), 201);
          }
          if (request.method == 'PUT' &&
              request.url.path.endsWith('/profit-targets/2')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final updated = {
              'id': 2,
              'locationId': 2,
              'locationName': 'Area Perkantoran',
              'amount': body['amount'],
              'lastSessionProfit': 35000,
              'achieved': false,
            };
            serverTargets[1] = updated;
            return http.Response(jsonEncode(updated), 200);
          }
          if (request.method == 'DELETE' &&
              request.url.path.endsWith('/profit-targets/2')) {
            serverTargets.removeWhere((t) => t['id'] == 2);
            return http.Response('', 204);
          }
          return http.Response('{"message":"Not found"}', 404);
        }),
      );

      final repo = RemoteProfitTargetRepository(client, cache: cache);

      // 1. Fetch online -> tersimpan ke cache SQLite.
      final initial = await repo.fetchAll();
      expect(initial, hasLength(1));
      expect(await cache.readAll(), hasLength(1));

      // 2. Create (POST) + Update (PUT) -> sinkron ke server & cache SQLite.
      final created = await repo.save('2', 120000);
      expect(created.id, 2);
      final updated = await repo.save('2', 150000);
      expect(updated.amount, 150000);
      expect(await cache.readAll(), hasLength(2));

      // 3. Offline fallback -> baca dari SQLite tanpa crash!
      offline = true;
      final fromCache = await repo.fetchAll();
      expect(fromCache, hasLength(2));
      expect(
        fromCache.firstWhere((t) => t.id == 2).amount,
        150000,
      );

      // 4. Online kembali -> Delete (DELETE) menghapus dari server & cache.
      offline = false;
      await repo.delete(2);
      expect(await cache.readAll(), hasLength(1));
    },
  );

  test(
    'RemoteProfitTargetRepository meneruskan error 422 dari server ke ProfitTargetViewModel',
    () async {
      final client = ApiClient(
        baseUrl: 'https://api.example.com/api/v1',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/locations')) {
            return http.Response(
              jsonEncode([
                {'id': 1, 'name': 'CFD Jam Gadang'},
              ]),
              200,
            );
          }
          if (request.method == 'GET' &&
              request.url.path.endsWith('/profit-targets')) {
            return http.Response(jsonEncode([]), 200);
          }
          if (request.method == 'POST' &&
              request.url.path.endsWith('/profit-targets')) {
            return http.Response(
              jsonEncode({
                'message': 'Data target laba tidak valid',
                'errors': {'amount': 'Target laba harus bilangan bulat minimal 100000'},
              }),
              422,
            );
          }
          return http.Response('{"message":"Error"}', 500);
        }),
      );

      final repo = RemoteProfitTargetRepository(client);
      await expectLater(
        () => repo.save('1', 200000),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.fieldErrors['amount'],
                'fieldErrors.amount',
                contains('minimal 100000'),
              ),
        ),
      );

      final vm = ProfitTargetViewModel(
        repository: repo,
        locationsRepository: LocationRepository(),
      );
      await vm.begin('1');
      expect(vm.status, ViewStatus.success);
      expect(vm.locations.single.name, 'CFD Jam Gadang');
      vm.changeAmount('200.000');
      final saved = await vm.save();
      expect(saved, isNull);
      expect(vm.saveError, contains('minimal 100000'));
      vm.dispose();
    },
  );

  test(
    'EvaluationViewModel mode remote memuat ranking, trend, dan targets dari API',
    () async {
      final client = ApiClient(
        baseUrl: 'https://api.example.com/api/v1',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/locations')) {
            return http.Response(
              jsonEncode([
                {'id': 1, 'name': 'CFD Jam Gadang'},
                {'id': 2, 'name': 'Area Perkantoran'},
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/evaluation/ranking')) {
            return http.Response(
              jsonEncode([
                {
                  'locationId': 2,
                  'locationName': 'Area Perkantoran',
                  'sessionCount': 2,
                  'totalSales': 100000,
                  'totalExpense': 30000,
                  'profit': 70000,
                  'averageProfitPerSession': 35000,
                },
                {
                  'locationId': 1,
                  'locationName': 'CFD Jam Gadang',
                  'sessionCount': 1,
                  'totalSales': 24000,
                  'totalExpense': 10000,
                  'profit': 14000,
                  'averageProfitPerSession': 14000,
                },
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/evaluation/trend')) {
            return http.Response(
              jsonEncode([
                {'periodStart': '2026-11-24', 'profit': 35000},
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/profit-targets')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'locationId': 2,
                  'locationName': 'Area Perkantoran',
                  'amount': 100000,
                  'lastSessionProfit': 35000,
                  'achieved': false,
                },
              ]),
              200,
            );
          }
          return http.Response('{"message":"Not found"}', 404);
        }),
      );

      final vm = EvaluationViewModel(
        locationsRepository: LocationRepository(),
        repository: RemoteEvaluationRepository(client),
        targetsRepository: RemoteProfitTargetRepository(client),
        now: () => DateTime(2026, 11, 24),
      );

      await vm.load();
      expect(vm.status, ViewStatus.success);
      expect(vm.selectedLocationId, '2');
      expect(vm.rankings, hasLength(2));
      expect(vm.averageFor('2'), 35000);
      expect(vm.sessionCountFor('2'), 2);
      expect(vm.points.single.profit, 35000);
      expect(vm.targetFor('2')?.amount, 100000);
      vm.dispose();
    },
  );
}
