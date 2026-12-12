import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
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
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_card.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_dialogs.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/expense_history_view.dart';
import 'package:lapakpindah/modules/pengeluaran/views/widgets/fixed_cost_list_view.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    await DbHelper.instance.closeAndReset();
  });

  group('SqlitePengeluaranCache (SQLite Offline Cache)', () {
    test(
      'menyimpan dan membaca sesi aktif, pengeluaran, limit, dan biaya tetap',
      () async {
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

        await cache.replaceExpensesForSession('2', [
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
        ], session: session);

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
      },
    );

    test(
      'RemotePengeluaranRepository fallback ke SQLite saat jaringan gagal',
      () async {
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
      },
    );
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

    test('ViewModel updateFixedCost memperbarui item di daftar', () async {
      LocalPengeluaranRepository().resetForTesting();
      final vm = PengeluaranViewModel(repository: LocalPengeluaranRepository());
      await vm.loadFixedCosts();
      final target = vm.fixedCosts.first;

      final ok = await vm.updateFixedCost(
        id: target.id,
        description: 'Sewa lapak diperbarui',
        amount: 35000,
      );

      expect(ok, isTrue);
      final updated = vm.fixedCosts.firstWhere((fc) => fc.id == target.id);
      expect(updated.description, 'Sewa lapak diperbarui');
      expect(updated.amount, 35000);
    });

    testWidgets(
      'FixedCostListView memicu onEdit dan dialog edit memformat Rupiah',
      (tester) async {
        const item = LocationFixedCost(
          id: 'lfc-1',
          locationId: 'loc-1',
          locationName: 'CFD Jam Gadang',
          description: 'Parkir gerobak',
          amount: 10000,
        );
        Map<String, dynamic>? dialogResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => FixedCostListView(
                  status: ViewStatus.success,
                  fixedCosts: const [item],
                  errorMessage: '',
                  onRetry: () {},
                  onAdd: () {},
                  onEdit: (fc) async {
                    dialogResult = await showEditFixedCostDialog(context, fc);
                  },
                  onDelete: (_) {},
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byTooltip('Ubah biaya tetap'));
        await tester.pumpAndSettle();

        expect(find.text('Ubah biaya tetap'), findsOneWidget);
        expect(find.text('10.000'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Jumlah'),
          '25000',
        );
        await tester.pump();
        expect(find.text('25.000'), findsOneWidget);

        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(dialogResult?['description'], 'Parkir gerobak');
        expect(dialogResult?['amount'], 25000.0);
      },
    );

    testWidgets(
      'ExpenseCard tidak overflow pada layar sempit dengan semua badge',
      (tester) async {
        final expense = Expense(
          id: 'exp-wrap',
          sessionId: 's1',
          description: 'Sewa tempat dan kebersihan pasar pagi',
          amount: 25000,
          category: ExpenseCategory.sewaRetribusi,
          receiptPhotoPath: '/tmp/nota.jpg',
          recordedAt: DateTime(2026, 12, 10, 9, 15),
          isFixedCost: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 240,
                  child: ExpenseCard(expense: expense, onTap: () {}),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Nota'), findsOneWidget);
        expect(find.text('Biaya tetap'), findsOneWidget);
      },
    );

    testWidgets('ExpenseHistoryView memfilter grup berdasarkan lokasi', (
      tester,
    ) async {
      final groups = [
        ExpenseHistoryGroup(
          session: SessionInfo(
            id: 's-1',
            locationId: 'loc-1',
            locationName: 'CFD Jam Gadang',
            openTime: DateTime(2026, 12, 10, 7, 0),
            plannedCloseTime: DateTime(2026, 12, 10, 11, 0),
          ),
          expenses: [
            Expense(
              id: 'e-1',
              sessionId: 's-1',
              description: 'Es batu CFD',
              amount: 10000,
              recordedAt: DateTime(2026, 12, 10, 7, 30),
            ),
          ],
          total: 10000,
        ),
        ExpenseHistoryGroup(
          session: SessionInfo(
            id: 's-2',
            locationId: 'loc-2',
            locationName: 'Pasar Atas',
            openTime: DateTime(2026, 12, 11, 8, 0),
            plannedCloseTime: DateTime(2026, 12, 11, 13, 0),
          ),
          expenses: [
            Expense(
              id: 'e-2',
              sessionId: 's-2',
              description: 'Parkir Pasar Atas',
              amount: 5000,
              recordedAt: DateTime(2026, 12, 11, 8, 15),
            ),
          ],
          total: 5000,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExpenseHistoryView(
              status: ViewStatus.success,
              groups: groups,
              errorMessage: '',
              onRetry: () {},
              onTapExpense: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Es batu CFD'), findsOneWidget);
      expect(find.text('Parkir Pasar Atas'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Pasar Atas'));
      await tester.pumpAndSettle();

      expect(find.text('Es batu CFD'), findsNothing);
      expect(find.text('Parkir Pasar Atas'), findsOneWidget);
    });
  });
}
