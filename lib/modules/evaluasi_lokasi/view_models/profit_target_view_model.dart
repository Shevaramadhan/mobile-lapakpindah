import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/rupiah_input_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/utils/view_status.dart';
import '../../sesi_lokasi/models/location.dart';
import '../../sesi_lokasi/repositories/location_repository.dart';
import '../models/profit_target.dart';
import '../repositories/profit_target_repository.dart';

/// State dan aksi form FR-18: View -> ViewModel -> Repository.
///
/// Seluruh field state bersifat private dengan getter read-only agar perubahan
/// state hanya dilakukan melalui method ViewModel (Enkapsulasi OOP & MVVM).
class ProfitTargetViewModel extends ChangeNotifier {
  ProfitTargetViewModel({
    required this.repository,
    required this.locationsRepository,
  });

  final ProfitTargetRepository repository;
  final LocationRepository locationsRepository;

  // ── State private ──
  ViewStatus _status = ViewStatus.loading;
  List<Location> _locations = [];
  List<ProfitTarget> _targets = [];
  String? _locationId;
  String _amountText = '';
  String? _saveError;
  bool _isSaving = false;
  bool _dirty = false;
  bool _disposed = false;
  int _request = 0;

  // ── Getter read-only untuk View ──
  ViewStatus get status => _status;
  List<Location> get locations => List.unmodifiable(_locations);
  String? get locationId => _locationId;
  String get amountText => _amountText;
  String? get saveError => _saveError;
  bool get isSaving => _isSaving;
  bool get dirty => _dirty;

  bool get isValid =>
      _locationId != null && Validators.profitTarget(_amountText) == null;

  /// Muat lokasi dan target lama; ID awal berasal dari layar Evaluasi.
  Future<void> begin(String? initialLocationId) async {
    // Nomor request mencegah hasil pemuatan lama menimpa form yang dibuka belakangan.
    final request = ++_request;
    _status = ViewStatus.loading;
    _saveError = null;
    _dirty = false;
    _locationId = null;
    _amountText = '';
    notifyListeners();
    try {
      final loadedLocations =
          await repository.fetchLocations() ??
          await locationsRepository.fetchAll();
      final loadedTargets = await repository.fetchAll();
      if (_disposed || request != _request) return;
      _locations = loadedLocations;
      _targets = loadedTargets;
      if (_locations.any((l) => l.id == initialLocationId)) {
        _locationId = initialLocationId;
        _amountText = _existingAmount(initialLocationId!);
      }
      _status = ViewStatus.success;
    } catch (e, st) {
      if (_disposed || request != _request) return;
      AppLogger.error(
        'Gagal memuat form target laba',
        tag: 'evaluasi.target',
        error: e,
        stackTrace: st,
      );
      _status = ViewStatus.error;
    }
    notifyListeners();
  }

  String _existingAmount(String id) {
    final amount = _targets
        .where((t) => t.locationId == id)
        .firstOrNull
        ?.amount;
    return amount == null ? '' : RupiahInputFormatter.formatAmount(amount);
  }

  /// Event dropdown: pilih lokasi dan tampilkan target yang sudah ada.
  void selectLocation(String? id) {
    if (_isSaving) return;
    _locationId = id;
    _amountText = id == null ? '' : _existingAmount(id);
    _dirty = true;
    _saveError = null;
    notifyListeners();
  }

  /// Event input: salin teks dari controller ke state ViewModel.
  void changeAmount(String text) {
    if (_isSaving || text == _amountText) return;
    _amountText = text;
    _dirty = true;
    _saveError = null;
    // context.watch pada View akan membangun ulang UI setelah state berubah.
    notifyListeners();
  }

  /// Simpan jika valid; kembalikan data hasil, atau null jika gagal.
  Future<SavedTarget?> save() async {
    if (_isSaving || !isValid) return null;
    // Salin input sebelum await agar data hasil sesuai transaksi yang disimpan.
    final location = _locations.where((l) => l.id == _locationId).firstOrNull;
    if (location == null) return null;
    // Tampilan `100.000` diubah menjadi integer 100000 sebelum disimpan.
    final amount = Validators.parseRupiah(_amountText)!;
    _isSaving = true;
    _saveError = null;
    notifyListeners();
    try {
      // Repository mengembalikan target tersimpan; hasil ini dikirim ke layar sukses.
      final target = await repository.save(location.id, amount);
      _dirty = false;
      return SavedTarget(target: target, locationName: location.name);
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan target laba ke server',
        tag: 'evaluasi.target',
        error: e,
        stackTrace: st,
      );
      _saveError = e.fieldErrors['amount'] ?? e.message;
      return null;
    } catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan target laba',
        tag: 'evaluasi.target',
        error: e,
        stackTrace: st,
      );
      // Form tetap terbuka dan isian tidak dibuang agar bisa dicoba lagi.
      _saveError =
          'Target gagal disimpan. Isian tetap tersimpan di form; coba lagi.';
      return null;
    } finally {
      _isSaving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
