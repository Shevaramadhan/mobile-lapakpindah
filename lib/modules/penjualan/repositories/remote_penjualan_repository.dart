import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:sqflite/sqflite.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/penjualan/models/location_price.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/models/sale.dart';

/// Sumber data server Modul 3. SQLite dipakai sebagai cache baca agar katalog,
/// harga lokasi, dan riwayat tetap tersedia ketika jaringan sedang terputus.
class RemotePenjualanRepository {
  RemotePenjualanRepository(this._api, {DbHelper? dbHelper})
    : _dbHelper = dbHelper ?? DbHelper.instance;

  final ApiClient _api;
  final DbHelper _dbHelper;
  final List<Product> _products = [];
  final List<LocationPrice> _prices = [];
  final List<Sale> _sales = [];

  List<Product> get products => List.unmodifiable(_products);
  List<Sale> get sales => List.unmodifiable(_sales);

  int _int(dynamic value) => (value as num).toInt();

  Product _productFromJson(Map<String, dynamic> json) => Product(
    id: _int(json['id']),
    name: json['name'] as String,
    sellingPrice: _int(json['sellingPrice']),
    isActive: json['isActive'] as bool? ?? true,
  );

  LocationPrice _priceFromJson(Map<String, dynamic> json) => LocationPrice(
    id: _int(json['id']),
    productId: _int(json['productId']),
    locationId: json['locationId'].toString(),
    price: _int(json['price']),
  );

  Sale _saleFromJson(Map<String, dynamic> json) => Sale(
    id: _int(json['id']),
    sessionId: json['sessionId'].toString(),
    productId: _int(json['productId']),
    quantity: _int(json['quantity']),
    unitPrice: _int(json['unitPrice']),
    recordedAt:
        DateTime.tryParse(
          (json['recordedAt'] ?? json['createdAt'] ?? '').toString(),
        )?.toLocal() ??
        DateTime.now(),
  );

  Future<void> initialize() async {
    await _loadProductCache();
    await refreshProducts();
  }

  Future<void> _loadProductCache() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'remote_products',
      orderBy: 'name COLLATE NOCASE',
    );

    _products
      ..clear()
      ..addAll(
        rows.map(
          (row) => Product(
            id: _int(row['id']),
            name: row['name'] as String,
            sellingPrice: _int(row['selling_price']),
            isActive: _int(row['is_active']) == 1,
          ),
        ),
      );
  }

  Future<void> _saveProducts(List<Product> products) async {
    final db = await _dbHelper.database;

    await db.transaction((txn) async {
      await txn.delete('remote_products');

      for (final product in products) {
        await txn.insert('remote_products', {
          'id': product.id,
          'name': product.name,
          'selling_price': product.sellingPrice,
          'is_active': product.isActive ? 1 : 0,
        });
      }
    });

    _products
      ..clear()
      ..addAll(products);
  }

  Future<List<Product>> refreshProducts() async {
    final rows = await _api.get('products') as List<dynamic>;

    final result = rows
        .map((row) => _productFromJson(Map<String, dynamic>.from(row as Map)))
        .toList();

    await _saveProducts(result);
    return products;
  }

  Future<Product> addProduct({
    required String name,
    required int sellingPrice,
  }) async {
    final row = await _api.post(
      'products',
      body: {'name': name.trim(), 'sellingPrice': sellingPrice},
    ) as Map<String, dynamic>;

    final product = _productFromJson(row);
    await _saveProducts([..._products, product]);

    return product;
  }

  Future<Product> updateProduct({
    required int id,
    required String name,
    required int sellingPrice,
    required bool isActive,
  }) async {
    final row = await _api.put(
      'products/$id',
      body: {
        'name': name.trim(),
        'sellingPrice': sellingPrice,
        'isActive': isActive,
      },
    ) as Map<String, dynamic>;

    final product = _productFromJson(row);

    await _saveProducts(
      _products.map((item) => item.id == id ? product : item).toList(),
    );

    return product;
  }

  Future<void> deleteProduct(int id) async {
    await _api.delete('products/$id');

    await _saveProducts(_products.where((item) => item.id != id).toList());

    final db = await _dbHelper.database;

    await db.delete(
      'remote_location_prices',
      where: 'product_id = ?',
      whereArgs: [id],
    );
  }

  Future<List<LocationPrice>> refreshPrices(String locationId) async {
    final db = await _dbHelper.database;

    final cachedRows = await db.query(
      'remote_location_prices',
      where: 'location_id = ?',
      whereArgs: [locationId],
    );

    _prices.removeWhere((item) => item.locationId == locationId);

    _prices.addAll(
      cachedRows.map(
        (row) => LocationPrice(
          id: _int(row['id']),
          productId: _int(row['product_id']),
          locationId: row['location_id'].toString(),
          price: _int(row['price']),
        ),
      ),
    );

    try {
      final rows = await _api.get(
        'location-prices',
        query: {'locationId': locationId},
      ) as List<dynamic>;

      final result = rows
          .map((row) => _priceFromJson(Map<String, dynamic>.from(row as Map)))
          .toList();

      await db.delete(
        'remote_location_prices',
        where: 'location_id = ?',
        whereArgs: [locationId],
      );

      for (final price in result) {
        await db.insert('remote_location_prices', {
          'id': price.id,
          'product_id': price.productId,
          'location_id': price.locationId,
          'price': price.price,
        });
      }

      _prices.removeWhere((item) => item.locationId == locationId);
      _prices.addAll(result);

      return List.unmodifiable(result);
    } on ApiException catch (error) {
      if (!error.isNetworkError) {
        rethrow;
      }

      return List.unmodifiable(
        _prices.where((item) => item.locationId == locationId),
      );
    }
  }

  Future<LocationPrice> setPrice({
    required int productId,
    required String locationId,
    required int price,
  }) async {
    final row = await _api.put(
      'location-prices',
      body: {
        'productId': productId,
        'locationId': int.parse(locationId),
        'price': price,
      },
    ) as Map<String, dynamic>;

    final item = _priceFromJson(row);

    _prices.removeWhere(
      (p) => p.productId == productId && p.locationId == locationId,
    );

    _prices.add(item);

    final db = await _dbHelper.database;

    await db.insert('remote_location_prices', {
      'id': item.id,
      'product_id': item.productId,
      'location_id': item.locationId,
      'price': item.price,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    return item;
  }

  Future<void> removePrice({
    required int productId,
    required String locationId,
  }) async {
    LocationPrice? item;

    for (final candidate in _prices) {
      if (candidate.productId == productId &&
          candidate.locationId == locationId) {
        item = candidate;
        break;
      }
    }

    if (item != null) {
      await _api.delete('location-prices/${item.id}');
    }

    _prices.removeWhere(
      (p) => p.productId == productId && p.locationId == locationId,
    );

    final db = await _dbHelper.database;

    await db.delete(
      'remote_location_prices',
      where: 'product_id = ? AND location_id = ?',
      whereArgs: [productId, locationId],
    );
  }

  int? specialPriceFor({required int productId, required String locationId}) {
    for (final item in _prices) {
      if (item.productId == productId && item.locationId == locationId) {
        return item.price;
      }
    }

    return null;
  }

  Future<List<Sale>> refreshSales(String sessionId) async {
    try {
      final rows = await _api.get(
        'sales',
        query: {'sessionId': sessionId},
      ) as List<dynamic>;

      final result = rows
          .map((row) => _saleFromJson(Map<String, dynamic>.from(row as Map)))
          .toList();

      final db = await _dbHelper.database;

      await db.delete(
        'remote_sales',
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );

      for (final sale in result) {
        await _cacheSale(sale);
      }

      _sales
        ..removeWhere((item) => item.sessionId == sessionId)
        ..addAll(result);

      return List.unmodifiable(result);
    } on ApiException catch (error) {
      if (!error.isNetworkError) {
        rethrow;
      }

      final db = await _dbHelper.database;

      final rows = await db.query(
        'remote_sales',
        where: 'session_id = ?',
        whereArgs: [sessionId],
        orderBy: 'recorded_at DESC',
      );

      final cached = rows
          .map(
            (row) => Sale(
              id: _int(row['id']),
              sessionId: row['session_id'].toString(),
              productId: _int(row['product_id']),
              quantity: _int(row['quantity']),
              unitPrice: _int(row['unit_price']),
              recordedAt: DateTime.parse(row['recorded_at'] as String),
            ),
          )
          .toList();

      _sales
        ..removeWhere((item) => item.sessionId == sessionId)
        ..addAll(cached);

      return List.unmodifiable(cached);
    }
  }

  Future<Sale> addSale({required int productId, required int quantity}) async {
    final row = await _api.post(
      'sales',
      body: {'productId': productId, 'quantity': quantity},
    ) as Map<String, dynamic>;

    final sale = _saleFromJson(row);

    _sales.insert(0, sale);
    await _cacheSale(sale);

    return sale;
  }

  Future<Sale> updateSaleQuantity({
    required int id,
    required int quantity,
  }) async {
    final row = await _api.put(
      'sales/$id',
      body: {'quantity': quantity},
    ) as Map<String, dynamic>;

    final sale = _saleFromJson(row);

    _sales.removeWhere((item) => item.id == id);
    _sales.insert(0, sale);

    await _cacheSale(sale);

    return sale;
  }

  Future<void> deleteSale(int id) async {
    await _api.delete('sales/$id');

    _sales.removeWhere((item) => item.id == id);

    final db = await _dbHelper.database;

    await db.delete('remote_sales', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> _cacheSale(Sale sale) async {
    final db = await _dbHelper.database;

    await db.insert('remote_sales', {
      'id': sale.id,
      'session_id': sale.sessionId,
      'product_id': sale.productId,
      'quantity': sale.quantity,
      'unit_price': sale.unitPrice,
      'recorded_at': sale.recordedAt.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>> getBreakEven() async =>
      Map<String, dynamic>.from(await _api.get('sales/break-even') as Map);

  Future<void> markBreakEvenNotified() async =>
      _api.post('sales/break-even/notified');
}
