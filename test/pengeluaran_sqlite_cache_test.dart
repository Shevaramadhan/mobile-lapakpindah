import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense_limit.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/sqlite_pengeluaran_cache.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/view_models/tambah_pengeluaran_view_model.dart';
import 'package:lapakpindah/modules/pengeluaran/views/tambah_pengeluaran_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    await DbHelper.instance.closeAndReset();
  });

  group('SqlitePengeluaranCache (SQLite Offline Cache)', () {
    test('menyimpan dan membaca sesi aktif, pengeluaran, limit, dan biaya tetap', () async {
      await DbHelper.instance.openInMemoryForTest(databaseFactoryFfi);
      final cache = SqlitePengeluaranCache();

      final session = SessionInfo(
        id: '2',
        locationId: '1',
        locationName: 'CFD Jam Gadang',
        openTime: DateTime.utc(2026, 12, 1, 1),
        plannedCloseTime: DateTime.utc(2026, 12, 1, 7),
      );
      await cache.saveActiveSession(session);

      final readSession = await cache.readActiveSession();
      expect(readSession, isNotNull);
      expect(readSession!.id, '2');
      expect(readSession.locationName, 'CFD Jam Gadang');

      await cache.replaceExpensesForSession(
        '2',
        [
          Expense(
            id: '10',
            sessionId: '2',
            description: 'Retribusi CFD',
            amount: 10000,
            category: ExpenseCategory.sewaRetribusi,
            recordedAt: DateTime.utc(2026, 12, 1, 1),
            isFixedCost: true,
          ),
          Expense(
            id: '11',
            sessionId: '2',
            description: 'Beli es batu',
            amount: 25000,
            category: ExpenseCategory.bahanBaku,
            recordedAt: DateTime.utc(2026, 12, 1, 2),
          ),
        ],
        session: session,
      );

      var cachedExpenses = await cache.readExpensesBySession('2');
      expect(cachedExpenses, hasLength(2));
      expect(cachedExpenses.first.description, 'Beli es batu');

      await cache.deleteExpense('11');
      cachedExpenses = await cache.readExpensesBySession('2');
      expect(cachedExpenses, hasLength(1));

      await cache.saveLimit(
        const ExpenseLimit(sessionId: '2', limitAmount: 50000),
        sessionId: '2',
      );
      await cache.markLimitNotified('2');
      final cachedLimit = await cache.readLimit('2');
      expect(cachedLimit?.limitAmount, 50000);
      expect(cachedLimit?.notified, isTrue);

      await cache.replaceFixedCosts([
        const LocationFixedCost(
          id: '1',
          locationId: '1',
          locationName: 'CFD Jam Gadang',
          description: 'Retribusi CFD',
          amount: 10000,
        ),
      ]);
      final cachedFixed = await cache.readAllFixedCosts();
      expect(cachedFixed.single.description, 'Retribusi CFD');
    });

    test('RemotePengeluaranRepository fallback ke SQLite saat jaringan gagal', () async {
      await DbHelper.instance.openInMemoryForTest(databaseFactoryFfi);
      final cache = SqlitePengeluaranCache();
      var offline = false;

      final api = ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient((request) async {
          if (offline) {
            throw http.ClientException('Tidak ada internet');
          }
          if (request.url.path == '/api/v1/sessions/active') {
            return http.Response(
              jsonEncode({
                'id': 2,
                'locationId': 1,
                'locationName': 'CFD Jam Gadang',
                'openedAt': '2026-12-01T01:00:00.000Z',
                'plannedCloseAt': '2026-12-01T07:00:00.000Z',
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/expenses') {
            return http.Response(
              jsonEncode([
                {
                  'id': 10,
                  'sessionId': 2,
                  'description': 'Es batu',
                  'amount': 15000,
                  'category': 'bahanBaku',
                  'receiptPhotoUrl': null,
                  'isFixedCost': false,
                  'recordedAt': '2026-12-01T01:30:00.000Z',
                },
              ]),
              200,
            );
          }
          if (request.url.path == '/api/v1/expense-limit') {
            return http.Response(
              jsonEncode({
                'sessionId': 2,
                'limitAmount': 50000,
                'totalExpense': 15000,
                'remaining': 35000,
                'notified': false,
              }),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      )..setToken('token-abc');

      final repo = RemotePengeluaranRepository(api, cache: cache);

      // Online: mengisi cache SQLite
      await repo.getActiveSession();
      await repo.fetchExpensesBySession('2');
      await repo.getLimit('2');

      // Offline: tetap terbaca dari SQLite
      offline = true;
      final cachedSession = await repo.getActiveSession();
      final cachedExpenses = await repo.fetchExpensesBySession('2');
      final cachedLimit = await repo.getLimit('2');

      expect(cachedSession?.locationName, 'CFD Jam Gadang');
      expect(cachedExpenses.single.description, 'Es batu');
      expect(cachedLimit?.limitAmount, 50000);
    });
  });

  group('Standar Audit ViewModel & PopScope Form', () {
    test('getter list ViewModel bersifat unmodifiable', () async {
      LocalPengeluaranRepository().resetForTesting();
      final vm = PengeluaranViewModel(repository: LocalPengeluaranRepository());
      await vm.loadData();

      expect(
        () => vm.expenses.add(
          Expense(
            id: 'x',
            sessionId: '1',
            description: 'Uji',
            amount: 1000,
            recordedAt: DateTime.now(),
          ),
        ),
        throwsUnsupportedError,
      );
    });

    testWidgets('PopScope konfirmasi tampil saat ada input belum disimpan', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => TambahPengeluaranViewModel(
              sessionId: 's1',
              repository: LocalPengeluaranRepository(),
            ),
            child: const TambahPengeluaranScreen(sessionId: 's1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contoh: beli es batu'),
        'Beli gas',
      );
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Buang pengeluaran?'), findsOneWidget);
    });
  });
}
