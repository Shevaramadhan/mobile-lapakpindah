import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';

void main() {
  RemotePengeluaranRepository repoWith(MockClientHandler handler) {
    final api = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient(handler),
    )..setToken('token-123');
    return RemotePengeluaranRepository(api, serverOrigin: 'http://test.local');
  }

  test(
    'getActiveSession & fetchExpensesBySession memetakan JSON kontrak',
    () async {
      final repo = repoWith((request) async {
        if (request.url.path == '/api/v1/sessions/active') {
          return http.Response(
            jsonEncode({
              'id': 2,
              'locationId': 1,
              'locationName': 'CFD Jam Gadang',
              'openedAt': '2026-11-24T01:00:00.000Z',
              'plannedCloseAt': '2026-11-24T07:00:00.000Z',
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/expenses' &&
            request.url.queryParameters['sessionId'] == '2') {
          return http.Response(
            jsonEncode([
              {
                'id': 10,
                'sessionId': 2,
                'description': 'Retribusi CFD',
                'amount': 10000,
                'category': 'sewaRetribusi',
                'receiptPhotoUrl': '/uploads/nota-10.jpg',
                'isFixedCost': true,
                'recordedAt': '2026-11-24T01:00:00.000Z',
              },
            ]),
            200,
          );
        }
        return http.Response('{"message":"Not found"}', 404);
      });

      final session = await repo.getActiveSession();
      expect(session, isNotNull);
      expect(session!.id, '2');
      expect(session.locationId, '1');
      expect(session.locationName, 'CFD Jam Gadang');

      final expenses = await repo.fetchExpensesBySession(session.id);
      expect(expenses, hasLength(1));
      expect(expenses.first.id, '10');
      expect(expenses.first.amount, 10000);
      expect(expenses.first.category, ExpenseCategory.sewaRetribusi);
      expect(expenses.first.isFixedCost, isTrue);
      expect(
        expenses.first.receiptPhotoPath,
        'http://test.local/uploads/nota-10.jpg',
      );
    },
  );

  test(
    'addExpense mengirim JSON bulat dan error 422 melempar ApiException',
    () async {
      late Map<String, dynamic> sentBody;
      final okRepo = repoWith((request) async {
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 11,
            'sessionId': 2,
            'description': 'Beli es batu',
            'amount': 35000,
            'category': 'bahanBaku',
            'receiptPhotoUrl': null,
            'isFixedCost': false,
            'recordedAt': '2026-11-24T02:00:00.000Z',
          }),
          201,
        );
      });

      final saved = await okRepo.addExpense(
        sessionId: '2',
        description: '  Beli es batu  ',
        amount: 35000,
        category: ExpenseCategory.bahanBaku,
      );
      expect(sentBody['amount'], 35000);
      expect(sentBody['category'], 'bahanBaku');
      expect(saved.id, '11');
      expect(saved.isFixedCost, isFalse);

      final errRepo = repoWith(
        (_) async => http.Response(
          jsonEncode({
            'message': 'Data pengeluaran tidak valid',
            'errors': {'amount': 'Jumlah biaya harus bilangan bulat minimal 1'},
          }),
          422,
        ),
      );

      await expectLater(
        errRepo.addExpense(sessionId: '2', description: 'Es batu', amount: 0),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.message,
                'message',
                'Data pengeluaran tidak valid',
              )
              .having(
                (e) => e.fieldErrors['amount'],
                'fieldErrors[amount]',
                'Jumlah biaya harus bilangan bulat minimal 1',
              ),
        ),
      );
    },
  );

  test('limit, fixed costs, dan history dipetakan dengan benar', () async {
    var notifiedCalled = false;
    final repo = repoWith((request) async {
      if (request.url.path == '/api/v1/expense-limit' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'sessionId': 2,
            'limitAmount': 50000,
            'totalExpense': 10000,
            'remaining': 40000,
            'notified': false,
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/expense-limit/notified' &&
          request.method == 'POST') {
        notifiedCalled = true;
        return http.Response('', 204);
      }
      if (request.url.path == '/api/v1/fixed-costs' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode([
            {
              'id': 1,
              'locationId': 1,
              'locationName': 'CFD Jam Gadang',
              'description': 'Retribusi CFD',
              'amount': 10000,
            },
          ]),
          200,
        );
      }
      if (request.url.path == '/api/v1/fixed-costs/1' &&
          request.method == 'PUT') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 1,
            'locationId': 1,
            'locationName': 'CFD Jam Gadang',
            'description': body['description'],
            'amount': body['amount'],
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/expenses/history') {
        return http.Response(
          jsonEncode([
            {
              'session': {
                'id': 1,
                'locationId': 2,
                'locationName': 'Area Perkantoran',
                'openedAt': '2026-11-23T01:00:00.000Z',
                'plannedCloseAt': '2026-11-23T07:00:00.000Z',
              },
              'expenses': [
                {
                  'id': 1,
                  'sessionId': 1,
                  'description': 'Es batu',
                  'amount': 15000,
                  'category': 'bahanBaku',
                  'receiptPhotoUrl': null,
                  'isFixedCost': false,
                  'recordedAt': '2026-11-23T02:00:00.000Z',
                },
              ],
              'total': 15000,
            },
          ]),
          200,
        );
      }
      return http.Response('{"message":"Not found"}', 404);
    });

    final limit = await repo.getLimit('2');
    expect(limit?.limitAmount, 50000);
    expect(limit?.notified, isFalse);

    await repo.markLimitNotified('2');
    expect(notifiedCalled, isTrue);

    final fixed = await repo.fetchAllFixedCosts();
    expect(fixed.single.locationName, 'CFD Jam Gadang');

    final updatedFixed = await repo.updateLocationFixedCost(
      id: '1',
      description: 'Retribusi CFD akhir pekan',
      amount: 25000,
    );
    expect(updatedFixed.description, 'Retribusi CFD akhir pekan');
    expect(updatedFixed.amount, 25000);

    final history = await repo.fetchHistoryGroupedBySession();
    expect(history.single.session.locationName, 'Area Perkantoran');
    expect(history.single.total, 15000);
  });
}
