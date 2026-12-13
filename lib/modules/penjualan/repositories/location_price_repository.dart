import 'package:lapakpindah/modules/penjualan/models/location_price.dart';

/// Penyimpanan harga khusus produk per lokasi (FR-13), terisolasi per instance.
class LocationPriceRepository {
  final List<LocationPrice> _prices = [];
  int _nextId = 1;

  int? getPrice({required int productId, required String locationId}) {
    for (final price in _prices) {
      if (price.productId == productId && price.locationId == locationId) {
        return price.price;
      }
    }
    return null;
  }

  LocationPrice setPrice({required int productId, required String locationId, required int price}) {
    if (price <= 0) throw ArgumentError('Harga khusus harus lebih dari Rp0.');
    final index = _prices.indexWhere(
      (item) => item.productId == productId && item.locationId == locationId,
    );
    if (index >= 0) {
      return _prices[index] = _prices[index].copyWith(price: price);
    }
    final created = LocationPrice(
      id: _nextId++,
      productId: productId,
      locationId: locationId,
      price: price,
    );
    _prices.add(created);
    return created;
  }

  void removePrice({required int productId, required String locationId}) {
    _prices.removeWhere(
      (item) => item.productId == productId && item.locationId == locationId,
    );
  }
}
