import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/modules/pengeluaran/models/expense.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';

/// ViewModel FORM Tambah Pengeluaran (M3: MVVM).
///
/// Menyimpan seluruh state form di satu tempat agar perubahan data
/// (keterangan, jumlah, proses simpan, pesan gagal) bisa diuji tanpa UI:
/// - [description] & [amountText] : isi form
/// - [isSaving]                    : proses simpan sedang berjalan (Frame 8)
/// - [saveError]                   : pesan gagal (Frame 9)
class TambahPengeluaranViewModel extends ChangeNotifier {
  TambahPengeluaranViewModel({
    required this.sessionId,
    PengeluaranRepository? repository,
  }) : _repository = repository ?? PengeluaranRepository.auto();

  final PengeluaranRepository _repository;

  /// Sesi tujuan pencatatan pengeluaran (dikirim dari layar Daftar).
  final String sessionId;

  // ── State form ──
  String _description = '';
  String _amountText = '';
  ExpenseCategory _category = ExpenseCategory.bahanBaku;
  bool _isSaving = false;
  String? _saveError;
  String? _receiptPhotoPath;
  bool _disposed = false;

  // ── Getter untuk UI ──
  String get description => _description;
  String get amountText => _amountText;
  ExpenseCategory get category => _category;
  bool get isSaving => _isSaving;
  String? get saveError => _saveError;
  String? get receiptPhotoPath => _receiptPhotoPath;

  /// Nominal hasil parsing. 0 jika teks belum berisi angka.
  double get amount => _parseAmount(_amountText);

  /// true jika pengguna sudah mengisi input yang belum tersimpan (untuk PopScope).
  bool get hasUnsavedInput =>
      _description.trim().isNotEmpty ||
      _amountText.trim().isNotEmpty ||
      (_receiptPhotoPath != null && _receiptPhotoPath!.isNotEmpty);

  /// Tombol Simpan aktif hanya jika form terisi (Frame 7: tombol nonaktif).
  bool get canSave =>
      !_isSaving && _description.trim().isNotEmpty && amount > 0;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  // ── Event: isi form ──

  void setDescription(String value) {
    if (_description == value) return;
    _description = value;
    _saveError = null;
    _safeNotify();
  }

  void setAmountText(String value) {
    if (_amountText == value) return;
    _amountText = value;
    _saveError = null;
    _safeNotify();
  }

  void setCategory(ExpenseCategory value) {
    if (_category == value) return;
    _category = value;
    _safeNotify();
  }

  void setReceiptPhotoPath(String? path) {
    _receiptPhotoPath = path;
    _safeNotify();
  }

  // ── Validation (dipakai validator TextFormField) ──

  String? validateDescription(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Keterangan wajib diisi';
    }
    return null;
  }

  String? validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Jumlah biaya wajib diisi';
    }
    if (value.trim().startsWith('-')) {
      return 'Jumlah biaya tidak boleh negatif';
    }
    final parsed = _parseAmount(value);
    if (parsed <= 0) {
      return 'Jumlah harus lebih dari Rp 0';
    }
    return null;
  }

  // ── Event: tombol Simpan ditekan ──

  /// Menyimpan pengeluaran. Mengembalikan objek [Expense] jika berhasil,
  /// atau null jika gagal (pesan tersedia di [saveError]).
  Future<Expense?> save() async {
    if (_isSaving) return null;

    _isSaving = true;
    _saveError = null;
    _safeNotify();

    try {
      final saved = await _repository.addExpense(
        sessionId: sessionId,
        description: _description,
        amount: amount,
        category: _category,
        receiptPhotoPath: _receiptPhotoPath,
      );
      return saved;
    } on ApiException catch (e, st) {
      AppLogger.error(
        'Gagal menyimpan pengeluaran ke server',
        tag: 'pengeluaran.form',
        error: e,
        stackTrace: st,
      );
      _saveError = e.message;
      return null;
    } on PengeluaranException catch (e) {
      _saveError = e.message;
      return null;
    } catch (e, st) {
      AppLogger.error(
        'Kesalahan tak terduga saat menyimpan pengeluaran',
        tag: 'pengeluaran.form',
        error: e,
        stackTrace: st,
      );
      _saveError = 'Pengeluaran gagal disimpan. Coba lagi.';
      return null;
    } finally {
      _isSaving = false;
      _safeNotify();
    }
  }

  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    _safeNotify();
  }

  /// "20.000" / "20000" / "Rp 20.000" / "20.000,50" → 20000.
  static double _parseAmount(String raw) {
    var trimmed = raw.trim();
    if (trimmed.startsWith('-')) return 0;
    if (trimmed.contains(',')) {
      trimmed = trimmed.split(',').first;
    }
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return double.tryParse(digits) ?? 0;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
