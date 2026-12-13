/// Satu catatan penjualan pada sebuah sesi jualan (FR-12).
class Sale {
  final int id;
  final String sessionId;
  final int productId;
  final int quantity;
  /// Harga yang berlaku saat transaksi dibuat; tidak berubah saat harga katalog berubah.
  final int unitPrice;
  final DateTime recordedAt;

  const Sale({
    required this.id,
    required this.sessionId,
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    required this.recordedAt,
  });

  int get total => quantity * unitPrice;

  Sale copyWith({int? quantity}) => Sale(
        id: id,
        sessionId: sessionId,
        productId: productId,
        quantity: quantity ?? this.quantity,
        unitPrice: unitPrice,
        recordedAt: recordedAt,
      );

  factory Sale.fromMap(Map<String, Object?> map) => Sale(
        id: map['id'] as int,
        sessionId: map['session_id'] as String,
        productId: map['product_id'] as int,
        quantity: map['quantity'] as int,
        unitPrice: map['unit_price'] as int,
        recordedAt: DateTime.parse(map['recorded_at'] as String),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'session_id': sessionId,
        'product_id': productId,
        'quantity': quantity,
        'unit_price': unitPrice,
        'recorded_at': recordedAt.toIso8601String(),
      };
}
