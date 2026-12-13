import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/home/repositories/home_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/remote_location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/remote_session_repository.dart';

void main() {
  group('HomeRepository mode server (VPS)', () {
    test('memuat sesi aktif, nama + koordinat lokasi (cold start), pengeluaran, dan penjualan break-even', () async {
      final mockHttp = MockClient((request) async {
        switch (request.url.path) {
          case '/api/v1/sessions/active':
            return http.Response(
              jsonEncode({
                'id': 2,
                'locationId': 1,
                'locationName': 'CFD Jam Gadang',
                'openedAt': '2026-12-13T01:00:00.000Z',
                'plannedCloseAt': '2026-12-13T05:00:00.000Z',
              }),
              200,
            );
          case '/api/v1/locations':
            return http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'name': 'CFD Jam Gadang',
                  'note': 'Ramai pagi',
                  'latitude': -0.3051,
                  'longitude': 100.3692,
                },
              ]),
              200,
            );
          case '/api/v1/expenses':
            return http.Response(
              jsonEncode([
                {
                  'id': 10,
                  'sessionId': 2,
                  'description': 'Retribusi CFD',
                  'amount': 10000,
                  'category': 'sewaRetribusi',
                  'isFixedCost': true,
                  'recordedAt': '2026-12-13T01:05:00.000Z',
                },
              ]),
              200,
            );
          case '/api/v1/sales/break-even':
            return http.Response(
              jsonEncode({
                'sessionId': 2,
                'totalSales': 24000,
                'totalExpense': 10000,
                'difference': 14000,
                'isBreakEven': true,
                'notified': false,
              }),
              200,
            );
          default:
            return http.Response('Not Found', 404);
        }
      });

      final api = ApiClient(
        baseUrl: 'https://example.test/api/v1',
        httpClient: mockHttp,
      );
      final repo = HomeRepository(
        sessionRepository: RemoteSessionRepository(api),
        locationRepository: RemoteLocationRepository(api),
        expenseRepository: RemotePengeluaranRepository(api),
        apiClient: api,
      );

      final summary = await repo.fetchSummary();

      expect(summary.isSessionActive, isTrue);
      expect(summary.locationName, 'CFD Jam Gadang');
      expect(summary.latitude, closeTo(-0.3051, 0.0001));
      expect(summary.longitude, closeTo(100.3692, 0.0001));
      expect(summary.totalExpense, 10000);
      expect(summary.totalSales, 24000);
      expect(summary.netProfit, 14000);
      expect(summary.isBreakEven, isTrue);
    });

    test('tetap menampilkan sesi dan pengeluaran meski endpoint Modul 3 (break-even) belum tersedia (404)', () async {
      final mockHttp = MockClient((request) async {
        switch (request.url.path) {
          case '/api/v1/sessions/active':
            return http.Response(
              jsonEncode({
                'id': 2,
                'locationId': 1,
                'locationName': 'CFD Jam Gadang',
                'openedAt': '2026-12-13T01:00:00.000Z',
                'plannedCloseAt': '2026-12-13T05:00:00.000Z',
              }),
              200,
            );
          case '/api/v1/locations':
            return http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'name': 'CFD Jam Gadang',
                  'latitude': -0.3051,
                  'longitude': 100.3692,
                },
              ]),
              200,
            );
          case '/api/v1/expenses':
            return http.Response(
              jsonEncode([
                {
                  'id': 10,
                  'sessionId': 2,
                  'description': 'Es Batu',
                  'amount': 15000,
                  'category': 'bahanBaku',
                  'isFixedCost': false,
                  'recordedAt': '2026-12-13T01:05:00.000Z',
                },
              ]),
              200,
            );
          default:
            return http.Response('{"message":"Not Found"}', 404);
        }
      });

      final api = ApiClient(
        baseUrl: 'https://example.test/api/v1',
        httpClient: mockHttp,
      );
      final repo = HomeRepository(
        sessionRepository: RemoteSessionRepository(api),
        locationRepository: RemoteLocationRepository(api),
        expenseRepository: RemotePengeluaranRepository(api),
        apiClient: api,
      );

      final summary = await repo.fetchSummary();

      expect(summary.isSessionActive, isTrue);
      expect(summary.locationName, 'CFD Jam Gadang');
      expect(summary.totalExpense, 15000);
      expect(summary.totalSales, 0);
      expect(summary.netProfit, -15000);
      expect(summary.isBreakEven, isFalse);
    });
  });
}
