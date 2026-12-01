import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_config.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense_limit.dart';
import 'package:lapakpindah/modules/pengeluaran/models/location_fixed_cost.dart';
import 'package:lapakpindah/modules/pengeluaran/models/session_info.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';

/// Implementasi remote repository Modul 2 yang terhubung ke backend Express via [ApiClient].
class RemotePengeluaranRepository implements PengeluaranRepository {
  RemotePengeluaranRepository(this._api, {String? serverOrigin})
    : _serverOrigin = serverOrigin ?? _deriveOrigin(ApiConfig.baseUrl);

  final ApiClient _api;
  final String _serverOrigin;

  static String _deriveOrigin(String baseUrl) {
    if (baseUrl.isEmpty) return '';
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return '';
    return uri.origin;
  }

  String? _resolveReceiptUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.isEmpty) return null;
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    if (_serverOrigin.isEmpty) return rawUrl;
    final path = rawUrl.startsWith('/') ? rawUrl : '/$rawUrl';
    return '$_serverOrigin$path';
  }

  Expense _expenseFromJson(Map<String, dynamic> json) => Expense(
    id: json['id'].toString(),
    sessionId: json['sessionId'].toString(),
    description: json['description'] as String,
    amount: (json['amount'] as num).toDouble(),
    category: ExpenseCategory.fromString(json['category'] as String?),
    receiptPhotoPath: _resolveReceiptUrl(json['receiptPhotoUrl'] as String?),
    recordedAt: DateTime.parse(json['recordedAt'] as String).toLocal(),
    isFixedCost: json['isFixedCost'] as bool? ?? false,
  );

  SessionInfo _sessionFromJson(Map<String, dynamic> json) => SessionInfo(
    id: json['id'].toString(),
    locationId: json['locationId']?.toString() ?? '',
    locationName: json['locationName'] as String,
    openTime: DateTime.parse(json['openedAt'] as String).toLocal(),
    plannedCloseTime: DateTime.parse(json['plannedCloseAt'] as String)
        .toLocal(),
  );

  LocationFixedCost _fixedCostFromJson(Map<String, dynamic> json) =>
      LocationFixedCost(
        id: json['id'].toString(),
        locationId: json['locationId'].toString(),
        locationName: (json['locationName'] as String?) ?? '',
        description: json['description'] as String,
        amount: (json['amount'] as num).toDouble(),
      );

  ExpenseLimit _limitFromJson(Map<String, dynamic> json) => ExpenseLimit(
    sessionId: json['sessionId'].toString(),
    limitAmount: (json['limitAmount'] as num).toDouble(),
    notified: json['notified'] as bool? ?? false,
  );

  @override
  Future<SessionInfo?> getActiveSession() async {
    final json = await _api.get('sessions/active');
    if (json == null) return null;
    return _sessionFromJson(json as Map<String, dynamic>);
  }

  @override
  Future<List<Expense>> applyLocationFixedCostsToSession({
    required String sessionId,
    required String locationId,
  }) async {
    return const [];
  }

  @override
  Future<void> setActiveSession(
    SessionInfo? session, {
    bool autoApplyFixedCosts = false,
  }) async {}

  @override
  Future<ExpenseLimit?> getLimit(String sessionId) async {
    final json = await _api.get('expense-limit');
    if (json == null) return null;
    return _limitFromJson(json as Map<String, dynamic>);
  }

  @override
  Future<List<Expense>> fetchExpensesBySession(String sessionId) async {
    final json = await _api.get(
      'expenses',
      query: {'sessionId': sessionId},
    ) as List<dynamic>;
    return json
        .map((e) => _expenseFromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Expense> addExpense({
    required String sessionId,
    required String description,
    required double amount,
    ExpenseCategory category = ExpenseCategory.bahanBaku,
    String? receiptPhotoPath,
    bool isFixedCost = false,
  }) async {
    final created = await _api.post(
      'expenses',
      body: {
        'description': description.trim(),
        'amount': amount.round(),
        'category': category.name,
      },
    ) as Map<String, dynamic>;

    if (receiptPhotoPath != null && receiptPhotoPath.isNotEmpty) {
      final uploaded = await _api.uploadFile(
        'expenses/${created['id']}/receipt',
        field: 'photo',
        filePath: receiptPhotoPath,
      ) as Map<String, dynamic>;
      return _expenseFromJson(uploaded);
    }

    return _expenseFromJson(created);
  }

  @override
  Future<Expense> updateExpense({
    required String id,
    required String description,
    required double amount,
    ExpenseCategory? category,
    String? receiptPhotoPath,
    String? previousReceiptPhotoPath,
  }) async {
    var result = await _api.put(
      'expenses/$id',
      body: {
        'description': description.trim(),
        'amount': amount.round(),
        'category': (category ?? ExpenseCategory.bahanBaku).name,
      },
    ) as Map<String, dynamic>;

    final hadReceipt =
        previousReceiptPhotoPath != null && previousReceiptPhotoPath.isNotEmpty;
    final hasNewReceipt =
        receiptPhotoPath != null && receiptPhotoPath.isNotEmpty;

    if (!hasNewReceipt && hadReceipt) {
      result =
          await _api.delete('expenses/$id/receipt') as Map<String, dynamic>;
    } else if (hasNewReceipt && receiptPhotoPath != previousReceiptPhotoPath) {
      result = await _api.uploadFile(
        'expenses/$id/receipt',
        field: 'photo',
        filePath: receiptPhotoPath,
      ) as Map<String, dynamic>;
    }

    return _expenseFromJson(result);
  }

  @override
  Future<void> deleteExpense(String id) async {
    await _api.delete('expenses/$id');
  }

  @override
  Future<List<Expense>> fetchAllExpenses() async {
    final groups = await fetchHistoryGroupedBySession();
    return groups.expand((g) => g.expenses).toList();
  }

  @override
  Future<List<ExpenseHistoryGroup>> fetchHistoryGroupedBySession() async {
    final json = await _api.get('expenses/history') as List<dynamic>;
    return json.map((item) {
      final map = item as Map<String, dynamic>;
      final session = _sessionFromJson(map['session'] as Map<String, dynamic>);
      final expenses = (map['expenses'] as List<dynamic>)
          .map((e) => _expenseFromJson(e as Map<String, dynamic>))
          .toList();
      final total = (map['total'] as num).toDouble();
      return ExpenseHistoryGroup(
        session: session,
        expenses: expenses,
        total: total,
      );
    }).toList();
  }

  @override
  Future<ExpenseLimit> setLimit({
    required String sessionId,
    required double limitAmount,
  }) async {
    final json = await _api.put(
      'expense-limit',
      body: {'limitAmount': limitAmount.round()},
    ) as Map<String, dynamic>;
    return _limitFromJson(json);
  }

  @override
  Future<void> markLimitNotified(String sessionId) async {
    await _api.post('expense-limit/notified');
  }

  @override
  Future<List<LocationFixedCost>> fetchAllFixedCosts() async {
    final json = await _api.get('fixed-costs') as List<dynamic>;
    return json
        .map((e) => _fixedCostFromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<LocationFixedCost>> fetchLocationFixedCosts(
    String locationId,
  ) async {
    final json = await _api.get(
      'fixed-costs',
      query: {'locationId': locationId},
    ) as List<dynamic>;
    return json
        .map((e) => _fixedCostFromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<LocationFixedCost> addLocationFixedCost({
    required String locationId,
    required String locationName,
    required String description,
    required double amount,
  }) async {
    final json = await _api.post(
      'fixed-costs',
      body: {
        'locationId': int.parse(locationId),
        'description': description.trim(),
        'amount': amount.round(),
      },
    ) as Map<String, dynamic>;
    return _fixedCostFromJson(json);
  }

  @override
  Future<void> deleteLocationFixedCost(String id) async {
    await _api.delete('fixed-costs/$id');
  }

  @override
  Future<List<LocationOption>> fetchLocations() async {
    final json = await _api.get('locations') as List<dynamic>;
    return json
        .map(
          (item) => LocationOption(
            id: (item as Map<String, dynamic>)['id'].toString(),
            name: item['name'] as String,
          ),
        )
        .toList();
  }
}
