import 'package:lapakpindah/modules/penjualan/models/sale.dart';

/// Repository transaksi Modul 3. Satu instance state dipakai lintas layar.
/// Penyimpanan saat ini in-memory; kontrak model sudah menyediakan serialisasi Map.
class SaleRepository {
  static const String demoSessionId = 'session-cfd-01';
  static const String demoLocationId = 'demo-cfd';
  static const String demoLocationName = 'CFD Jam Gadang';
  static const int demoSessionExpense = 160000;

  final List<Sale> _sales = [];
  final Set<String> _breakEvenNotifiedSessions = {};
  int _nextId = 1;

  List<Sale> getSalesBySession(String sessionId) => List.unmodifiable(
        _sales.where((sale) => sale.sessionId == sessionId),
      );

  bool hasSalesForProduct(int productId) =>
      _sales.any((sale) => sale.productId == productId);

  int getTotalBySession(String sessionId) => getSalesBySession(sessionId)
      .fold(0, (sum, sale) => sum + sale.total);

  bool hasBreakEvenNotification(String sessionId) =>
      _breakEvenNotifiedSessions.contains(sessionId);

  void markBreakEvenNotification(String sessionId) {
    _breakEvenNotifiedSessions.add(sessionId);
  }

  Sale addSale({
    required String sessionId,
    required int productId,
    required int quantity,
    required int unitPrice,
  }) {
    if (sessionId.trim().isEmpty || productId <= 0 || quantity <= 0 || unitPrice <= 0) {
      throw ArgumentError('Data transaksi tidak valid.');
    }
    final sale = Sale(
      id: _nextId++,
      sessionId: sessionId,
      productId: productId,
      quantity: quantity,
      unitPrice: unitPrice,
      recordedAt: DateTime.now(),
    );
    _sales.add(sale);
    return sale;
  }

  Sale updateQuantity({required int id, required int quantity}) {
    if (quantity <= 0) throw ArgumentError('Jumlah terjual harus lebih dari 0.');
    final index = _sales.indexWhere((sale) => sale.id == id);
    if (index < 0) throw StateError('Catatan penjualan tidak ditemukan.');
    return _sales[index] = _sales[index].copyWith(quantity: quantity);
  }

  void deleteSale({required int id}) {
    final index = _sales.indexWhere((sale) => sale.id == id);
    if (index < 0) throw StateError('Catatan penjualan tidak ditemukan.');
    _sales.removeAt(index);
  }

  /// Mengisolasi data antar-unit-test.
  void resetForTesting() {
    _sales.clear();
    _breakEvenNotifiedSessions.clear();
    _nextId = 1;
  }
}
