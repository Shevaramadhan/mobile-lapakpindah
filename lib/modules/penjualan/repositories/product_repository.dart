import 'package:lapakpindah/modules/penjualan/models/product.dart';

/// Repository produk lokal. Tidak bergantung pada repository transaksi.
/// Pemeriksaan apakah produk pernah terjual dilakukan di SaleViewModel.
class ProductRepository {
  ProductRepository({List<Product> initialProducts = const []})
      : _products = List<Product>.of(initialProducts) {
    _nextId = _products.fold<int>(0, (maxId, item) => item.id > maxId ? item.id : maxId) + 1;
  }

  final List<Product> _products;
  int _nextId = 1;

  List<Product> getAllProducts() => List.unmodifiable(_products);
  List<Product> getActiveProducts() =>
      List.unmodifiable(_products.where((product) => product.isActive));

  Product? getProductById(int id) {
    for (final product in _products) {
      if (product.id == id) return product;
    }
    return null;
  }

  void _validate(String name, int price) {
    if (name.trim().isEmpty) throw ArgumentError('Nama produk wajib diisi.');
    if (price <= 0) throw ArgumentError('Harga harus lebih dari Rp0.');
  }

  Product addProduct({required String name, required int sellingPrice}) {
    _validate(name, sellingPrice);
    final product = Product(
      id: _nextId++,
      name: name.trim(),
      sellingPrice: sellingPrice,
    );
    _products.add(product);
    return product;
  }

  Product updateProduct({required int id, required String name, required int sellingPrice}) {
    _validate(name, sellingPrice);
    final index = _products.indexWhere((product) => product.id == id);
    if (index < 0) throw StateError('Produk tidak ditemukan.');
    return _products[index] = _products[index].copyWith(
      name: name.trim(),
      sellingPrice: sellingPrice,
    );
  }

  Product setProductActive({required int id, required bool isActive}) {
    final index = _products.indexWhere((product) => product.id == id);
    if (index < 0) throw StateError('Produk tidak ditemukan.');
    return _products[index] = _products[index].copyWith(isActive: isActive);
  }

  void deleteProduct({required int id}) {
    final index = _products.indexWhere((product) => product.id == id);
    if (index < 0) throw StateError('Produk tidak ditemukan.');
    _products.removeAt(index);
  }
}
