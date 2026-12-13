import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/services/notification_inbox_service.dart';
import 'package:lapakpindah/core/utils/format_rupiah.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/penjualan/repositories/remote_penjualan_repository.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/penjualan/models/product.dart';
import 'package:lapakpindah/modules/penjualan/models/sale.dart';
import 'package:lapakpindah/modules/penjualan/repositories/location_price_repository.dart';
import 'package:lapakpindah/modules/penjualan/repositories/product_repository.dart';
import 'package:lapakpindah/modules/penjualan/repositories/sale_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/remote_pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

/// ViewModel Modul 3: produk, harga lokasi, penjualan, riwayat, dan balik modal.
class SaleViewModel extends ChangeNotifier {
  SaleViewModel({
    ProductRepository? productRepository,
    SaleRepository? saleRepository,
    LocationPriceRepository? priceRepository,
    this._sessionRepository,
    this._locationRepository,
    this._expenseRepository,
    NotificationService? notificationService,
  }) : _productRepository = productRepository ?? ProductRepository(),
       _saleRepository = saleRepository ?? SaleRepository(),
       _priceRepository = priceRepository ?? LocationPriceRepository(),
       _notificationService = notificationService ?? NotificationService(),
       _remoteRepository = ApiClient.shared == null
           ? null
           : RemotePenjualanRepository(ApiClient.shared!) {
    if (_sessionRepository == null) {
      // Fallback hanya untuk widget/unit test yang membuat ViewModel mandiri.
      _activeSessionId = SaleRepository.demoSessionId;
      _activeLocationId = SaleRepository.demoLocationId;
      _locationName = SaleRepository.demoLocationName;
      _sessionExpense = SaleRepository.demoSessionExpense;
      loadHistory();
    } else {
      refreshSessionData();
    }
  }

  final ProductRepository _productRepository;
  final SaleRepository _saleRepository;
  final LocationPriceRepository _priceRepository;
  final SessionRepository? _sessionRepository;
  final LocationRepository? _locationRepository;
  final PengeluaranRepository? _expenseRepository;
  final NotificationService _notificationService;
  final RemotePenjualanRepository? _remoteRepository;

  bool _serverBreakEvenNotified = false;

  String? _activeSessionId;
  String? _activeLocationId;
  String _locationName = 'Belum ada sesi aktif';
  int _sessionExpense = 0;
  bool _isSessionLoading = false;
  bool _isSaving = false;
  Product? _selectedProduct;
  String _quantityInput = '';
  String? _errorMessage;
  String? _successMessage;
  Sale? _lastSavedSale;
  List<Sale> _sales = [];
  ViewStatus _historyStatus = ViewStatus.success;
  bool _disposed = false;

  List<Product> get products =>
      _remoteRepository?.products.where((p) => p.isActive).toList() ??
      _productRepository.getActiveProducts();

  List<Product> get allProducts =>
      _remoteRepository?.products ?? _productRepository.getAllProducts();

  Product? get selectedProduct => _selectedProduct;
  String get quantityInput => _quantityInput;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  Sale? get lastSavedSale => _lastSavedSale;
  List<Sale> get sales => List.unmodifiable(_sales);
  ViewStatus get historyStatus => _historyStatus;
  bool get isSaving => _isSaving;
  bool get isSessionLoading => _isSessionLoading;
  bool get hasActiveSession => _activeSessionId != null;
  String? get activeSessionId => _activeSessionId;
  String? get activeLocationId => _activeLocationId;
  String get locationName => _locationName;
  int get sessionExpense => _sessionExpense;
  int? get quantity => int.tryParse(_quantityInput.trim());

  int get totalSales => _sales.fold(0, (sum, sale) => sum + sale.total);

  int get balance => totalSales - sessionExpense;

  bool get isBreakEven =>
      hasActiveSession && sessionExpense > 0 && balance >= 0;

  String get sessionLabel => _activeSessionId == null
      ? 'Tidak ada sesi aktif'
      : 'Sesi $_activeSessionId';

  Product? _findProduct(int id) {
    for (final product in allProducts) {
      if (product.id == id) {
        return product;
      }
    }
    return null;
  }

  String getProductName(int id) => _findProduct(id)?.name ?? 'Produk #$id';

  String _messageOf(Object error) {
    if (error is ArgumentError) {
      return error.message.toString();
    }
    if (error is StateError) {
      return error.message;
    }
    return error.toString();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Mengambil sesi aktif dari Modul 1 dan biaya aktual dari repository Modul 2.
  Future<void> refreshSessionData() async {
    final sessionRepository = _sessionRepository;

    if (sessionRepository == null &&
        _expenseRepository is! RemotePengeluaranRepository) {
      return;
    }

    _isSessionLoading = true;

    if (!_disposed) {
      notifyListeners();
    }

    try {
      String? sessionId;
      String? locationId;
      String? resolvedLocationName;

      if (_expenseRepository is RemotePengeluaranRepository) {
        // Mode server: gunakan endpoint sesi aktif Modul 1 melalui repository Modul 2.
        final remoteSession = await _expenseRepository.getActiveSession();

        sessionId = remoteSession?.id;
        locationId = remoteSession?.locationId;
        resolvedLocationName = remoteSession?.locationName;
      } else {
        // Guard eksplisit agar repository terpromosi non-null di cabang lokal.
        if (sessionRepository == null) {
          throw StateError('SessionRepository tidak tersedia.');
        }

        final localSession = await sessionRepository.fetchActive();

        sessionId = localSession?.id;
        locationId = localSession?.locationId;

        resolvedLocationName = localSession == null
            ? null
            : _locationRepository?.findById(localSession.locationId)?.name;
      }

      if (_remoteRepository != null) {
        // Katalog tetap memakai cache SQLite jika endpoint sedang offline.
        try {
          await _remoteRepository.initialize();
        } catch (_) {
          // Cache sudah dibaca.
        }
      }

      if (sessionId == null) {
        _activeSessionId = null;
        _activeLocationId = null;
        _locationName = 'Belum ada sesi aktif';
        _sessionExpense = 0;
        _sales = [];
      } else {
        _activeSessionId = sessionId;
        _activeLocationId = locationId;
        _locationName = resolvedLocationName ?? 'Lokasi jualan';

        if (_expenseRepository != null) {
          final expenses = await _expenseRepository.fetchExpensesBySession(
            sessionId,
          );

          _sessionExpense = expenses.fold<int>(
            0,
            (sum, expense) => sum + expense.amount.round(),
          );
        } else {
          _sessionExpense = 0;
        }

        if (_remoteRepository != null) {
          if (locationId != null && int.tryParse(locationId) != null) {
            await _remoteRepository.refreshPrices(locationId);
          }

          _sales = await _remoteRepository.refreshSales(sessionId);

          try {
            final be = await _remoteRepository.getBreakEven();
            _serverBreakEvenNotified = be['notified'] == true;
          } catch (_) {
            // Status BEP tetap dihitung dari data cache.
          }
        } else {
          _sales = _saleRepository.getSalesBySession(sessionId);
        }
      }

      _historyStatus = ViewStatus.success;
      _errorMessage = null;
    } catch (error) {
      _historyStatus = ViewStatus.error;
      _errorMessage =
          'Data sesi atau pengeluaran gagal dimuat: ${_messageOf(error)}';
    } finally {
      _isSessionLoading = false;

      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  // ── FR-11: CRUD produk ──
  Future<bool> addProduct({
    required String name,
    required int sellingPrice,
    int? specialPrice,
  }) async {
    try {
      if (name.trim().isEmpty || sellingPrice <= 0) {
        throw ArgumentError('Nama produk dan harga jual wajib valid.');
      }

      if (specialPrice != null && specialPrice <= 0) {
        throw ArgumentError('Harga khusus harus lebih dari Rp0.');
      }

      final locationId = _activeLocationId;

      if (specialPrice != null && locationId == null) {
        throw StateError(
          'Buka sesi jualan terlebih dahulu untuk mengatur harga khusus lokasi.',
        );
      }

      if (_remoteRepository != null) {
        final product = await _remoteRepository.addProduct(
          name: name,
          sellingPrice: sellingPrice,
        );

        if (specialPrice != null && locationId != null) {
          await _remoteRepository.setPrice(
            productId: product.id,
            locationId: locationId,
            price: specialPrice,
          );
        }
      } else {
        final product = _productRepository.addProduct(
          name: name,
          sellingPrice: sellingPrice,
        );

        if (specialPrice != null && locationId != null) {
          _priceRepository.setPrice(
            productId: product.id,
            locationId: locationId,
            price: specialPrice,
          );
        }
      }

      _errorMessage = null;
      _successMessage = 'Produk berhasil ditambahkan.';
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProduct({
    required int id,
    required String name,
    required int sellingPrice,
    int? specialPrice,
  }) async {
    try {
      if (name.trim().isEmpty || sellingPrice <= 0) {
        throw ArgumentError('Nama produk dan harga jual wajib valid.');
      }

      if (specialPrice != null && specialPrice <= 0) {
        throw ArgumentError('Harga khusus harus lebih dari Rp0.');
      }

      final locationId = _activeLocationId;

      if (_remoteRepository != null) {
        final existing = allProducts.where((p) => p.id == id).first;

        await _remoteRepository.updateProduct(
          id: id,
          name: name,
          sellingPrice: sellingPrice,
          isActive: existing.isActive,
        );

        if (locationId != null) {
          if (specialPrice == null) {
            await _remoteRepository.removePrice(
              productId: id,
              locationId: locationId,
            );
          } else {
            await _remoteRepository.setPrice(
              productId: id,
              locationId: locationId,
              price: specialPrice,
            );
          }
        }
      } else {
        _productRepository.updateProduct(
          id: id,
          name: name,
          sellingPrice: sellingPrice,
        );

        if (locationId != null) {
          if (specialPrice == null) {
            _priceRepository.removePrice(productId: id, locationId: locationId);
          } else {
            _priceRepository.setPrice(
              productId: id,
              locationId: locationId,
              price: specialPrice,
            );
          }
        }
      }

      _selectedProduct = null;
      _errorMessage = null;
      _successMessage = 'Produk berhasil diperbarui.';
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> setProductActive({
    required int id,
    required bool isActive,
  }) async {
    try {
      if (_remoteRepository != null) {
        final existing = allProducts.where((p) => p.id == id).first;

        await _remoteRepository.updateProduct(
          id: id,
          name: existing.name,
          sellingPrice: existing.sellingPrice,
          isActive: isActive,
        );
      } else {
        _productRepository.setProductActive(id: id, isActive: isActive);
      }

      if (_selectedProduct?.id == id && !isActive) {
        _selectedProduct = null;
      }

      _successMessage = isActive
          ? 'Produk diaktifkan.'
          : 'Produk dinonaktifkan.';
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteProduct(int id) async {
    try {
      if (_remoteRepository != null) {
        await _remoteRepository.deleteProduct(id);
      } else {
        if (_saleRepository.hasSalesForProduct(id)) {
          throw StateError(
            'Produk memiliki riwayat penjualan. Nonaktifkan sebagai gantinya.',
          );
        }

        _productRepository.deleteProduct(id: id);

        final locationId = _activeLocationId;

        if (locationId != null) {
          _priceRepository.removePrice(productId: id, locationId: locationId);
        }
      }

      if (_selectedProduct?.id == id) {
        _selectedProduct = null;
      }

      _successMessage = 'Produk dihapus.';
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      notifyListeners();
      return false;
    }
  }

  // ── FR-13: harga khusus per lokasi ──
  int? specialPriceFor(int productId) {
    final locationId = _activeLocationId;

    if (locationId == null) {
      return null;
    }

    return _remoteRepository?.specialPriceFor(
          productId: productId,
          locationId: locationId,
        ) ??
        _priceRepository.getPrice(productId: productId, locationId: locationId);
  }

  int priceFor(Product product) =>
      specialPriceFor(product.id) ?? product.sellingPrice;

  // ── FR-12: pencatatan penjualan ──
  int get total {
    final product = _selectedProduct;
    final amount = quantity;

    if (product == null || amount == null || amount <= 0) {
      return 0;
    }

    return priceFor(product) * amount;
  }

  void selectProduct(Product? product) {
    if (_isSaving) {
      return;
    }

    _selectedProduct =
        product != null &&
            product.isActive &&
            products.any((item) => item.id == product.id)
        ? _findProduct(product.id)
        : null;

    _clearFeedback();
    notifyListeners();
  }

  void updateQuantity(String value) {
    if (_isSaving) {
      return;
    }

    _quantityInput = value;
    _clearFeedback();
    notifyListeners();
  }

  void _clearFeedback() {
    _errorMessage = null;
    _successMessage = null;
  }

  Future<void> loadHistory() async {
    try {
      final sessionId = _activeSessionId;

      if (sessionId == null) {
        _sales = [];
      } else if (_remoteRepository != null) {
        _sales = await _remoteRepository.refreshSales(sessionId);
      } else {
        _sales = _saleRepository.getSalesBySession(sessionId);
      }

      _historyStatus = ViewStatus.success;
    } catch (error) {
      _historyStatus = ViewStatus.error;
      _errorMessage = 'Riwayat penjualan gagal dimuat: ${_messageOf(error)}';
    }

    notifyListeners();
  }

  Future<void> _notifyBreakEvenIfCrossed({required int previousTotal}) async {
    final sessionId = _activeSessionId;
    final expense = _sessionExpense;
    final salesAtCrossing = totalSales;
    final locationAtCrossing = _locationName;

    if (sessionId == null ||
        expense <= 0 ||
        previousTotal >= expense ||
        salesAtCrossing < expense ||
        (_serverBreakEvenNotified ||
            _saleRepository.hasBreakEvenNotification(sessionId))) {
      return;
    }

    try {
      final preferences = await SharedPreferences.getInstance();
      final preferenceKey = 'lapakpindah_break_even_notified_$sessionId';

      if (preferences.getBool(preferenceKey) == true) {
        _saleRepository.markBreakEvenNotification(sessionId);

        if (_remoteRepository != null && !_serverBreakEvenNotified) {
          await _remoteRepository.markBreakEvenNotified();
          _serverBreakEvenNotified = true;
        }

        return;
      }

      await _notificationService.showBreakEvenAchieved(
        sessionId: sessionId,
        locationName: locationAtCrossing,
        totalSales: salesAtCrossing,
        totalExpense: expense,
      );

      _saleRepository.markBreakEvenNotification(sessionId);

      if (_remoteRepository != null) {
        await _remoteRepository.markBreakEvenNotified();
        _serverBreakEvenNotified = true;
      }

      await preferences.setBool(preferenceKey, true);
    } catch (_) {
      // Gagal mengirim notifikasi tidak membatalkan transaksi penjualan.
      _errorMessage =
          'Penjualan tersimpan, tetapi notifikasi balik modal gagal dikirim.';
    }
  }

  Future<void> _addSaleInboxNotification(
    Sale sale, {
    required String title,
    required String body,
  }) async {
    await notificationInboxService.addNotification(
      id: 'sale_${sale.id}_${sale.recordedAt.microsecondsSinceEpoch}',
      title: title,
      body: body,
      type: 'penjualan',
      payload: {'type': 'penjualan', 'sessionId': sale.sessionId},
    );
  }

  Future<bool> saveSale() async {
    if (_isSaving) {
      return false;
    }

    _clearFeedback();
    _lastSavedSale = null;

    final sessionId = _activeSessionId;
    final product = _selectedProduct;
    final amount = quantity;

    if (sessionId == null) {
      _errorMessage =
          'Buka sesi jualan terlebih dahulu sebelum mencatat penjualan.';
      notifyListeners();
      return false;
    }

    if (product == null) {
      _errorMessage = 'Pilih produk terlebih dahulu.';
      notifyListeners();
      return false;
    }

    if (amount == null || amount <= 0) {
      _errorMessage =
          'Jumlah terjual harus berupa bilangan bulat lebih dari 0.';
      notifyListeners();
      return false;
    }

    _isSaving = true;
    notifyListeners();

    try {
      final previousTotal = totalSales;

      if (_remoteRepository != null) {
        _lastSavedSale = await _remoteRepository.addSale(
          productId: product.id,
          quantity: amount,
        );

        _sales = await _remoteRepository.refreshSales(sessionId);
      } else {
        _lastSavedSale = _saleRepository.addSale(
          sessionId: sessionId,
          productId: product.id,
          quantity: amount,
          unitPrice: priceFor(product),
        );

        _sales = _saleRepository.getSalesBySession(sessionId);
      }

      await _notifyBreakEvenIfCrossed(previousTotal: previousTotal);

      _successMessage = 'Penjualan berhasil disimpan.';

      final savedSale = _lastSavedSale;

      if (savedSale != null) {
        await _addSaleInboxNotification(
          savedSale,
          title: 'Penjualan berhasil dicatat',
          body:
              '${product.name} · $amount item · ${formatRupiah(savedSale.total)}',
        );
      }

      _selectedProduct = null;
      _quantityInput = '';

      return true;
    } catch (error) {
      _errorMessage = 'Penjualan gagal disimpan: ${_messageOf(error)}';
      return false;
    } finally {
      _isSaving = false;

      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Kasir cepat: satu ketukan pada kartu produk langsung mencatat +1 (FR-12).
  Future<bool> quickTapSale(Product product) async {
    if (_isSaving) {
      return false;
    }

    final sessionId = _activeSessionId;

    if (sessionId == null) {
      _errorMessage =
          'Buka sesi jualan terlebih dahulu sebelum mencatat penjualan.';
      notifyListeners();
      return false;
    }

    if (!product.isActive) {
      return false;
    }

    _isSaving = true;
    _clearFeedback();
    notifyListeners();

    try {
      final previousTotal = totalSales;

      if (_remoteRepository != null) {
        _lastSavedSale = await _remoteRepository.addSale(
          productId: product.id,
          quantity: 1,
        );

        _sales = await _remoteRepository.refreshSales(sessionId);
      } else {
        _lastSavedSale = _saleRepository.addSale(
          sessionId: sessionId,
          productId: product.id,
          quantity: 1,
          unitPrice: priceFor(product),
        );

        _sales = _saleRepository.getSalesBySession(sessionId);
      }

      await _notifyBreakEvenIfCrossed(previousTotal: previousTotal);

      _successMessage = '${product.name} berhasil dicatat (+1).';

      final savedSale = _lastSavedSale;

      if (savedSale != null) {
        await _addSaleInboxNotification(
          savedSale,
          title: 'Penjualan berhasil dicatat',
          body: '${product.name} · 1 item · ${formatRupiah(savedSale.total)}',
        );
      }

      return true;
    } catch (error) {
      _errorMessage = 'Penjualan gagal dicatat: ${_messageOf(error)}';
      return false;
    } finally {
      _isSaving = false;

      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  Future<bool> updateSaleQuantity({
    required int id,
    required int quantity,
  }) async {
    try {
      if (quantity <= 0) {
        throw ArgumentError('Jumlah terjual harus lebih dari 0.');
      }

      final previousTotal = totalSales;
      final sessionId = _activeSessionId;

      if (_remoteRepository != null) {
        await _remoteRepository.updateSaleQuantity(id: id, quantity: quantity);

        if (sessionId != null) {
          _sales = await _remoteRepository.refreshSales(sessionId);
        }
      } else {
        _saleRepository.updateQuantity(id: id, quantity: quantity);

        _sales = sessionId == null
            ? []
            : _saleRepository.getSalesBySession(sessionId);
      }

      await _notifyBreakEvenIfCrossed(previousTotal: previousTotal);

      _errorMessage = null;
      _successMessage = 'Catatan penjualan diperbarui.';
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteSale(int id) async {
    try {
      final sessionId = _activeSessionId;

      if (_remoteRepository != null) {
        await _remoteRepository.deleteSale(id);

        if (sessionId != null) {
          _sales = await _remoteRepository.refreshSales(sessionId);
        }
      } else {
        _saleRepository.deleteSale(id: id);

        _sales = sessionId == null
            ? []
            : _saleRepository.getSalesBySession(sessionId);
      }

      _errorMessage = null;
      _successMessage = 'Catatan penjualan dihapus.';
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      notifyListeners();
      return false;
    }
  }
}
