import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/maps_service.dart';

/// Menyimpan state daftar lokasi dan proses simpan, lalu memberi tahu View
/// lewat `notifyListeners()` setiap kali state berubah.
class LocationViewModel extends ChangeNotifier {
  // ── Sumber data ──
  LocationViewModel({
    LocationRepository? repository,
    LocationService? locationService,
    MapsService? mapsService,
  }) : _repository = repository ?? LocationRepository(),
       _locationService = locationService ?? const LocationService(),
       _mapsService = mapsService ?? const MapsService();
  final LocationRepository _repository;

  /// GPS perangkat (FR-02). Bisa diganti versi palsu saat testing.
  final LocationService _locationService;

  /// Google Maps: petunjuk arah ke lokasi (FR-04).
  final MapsService _mapsService;

  // ── State daftar lokasi ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<Location> _locations = [];

  // ── State proses simpan (form tambah lokasi) ──
  bool _isSaving = false;
  String? _saveError;

  // ── State proses hapus ──
  String? _deleteError;

  // ── State koordinat GPS di form (FR-02) ──
  bool _isLocating = false;
  LocationCoordinates? _pickedCoordinates;
  LocationServiceException? _locationError;

  // ── Getter untuk UI (UI hanya membaca, tidak mengubah langsung) ──
  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<Location> get locations => _locations;
  bool get isSaving => _isSaving;
  String? get saveError => _saveError;
  String? get deleteError => _deleteError;
  bool get isLocating => _isLocating;
  LocationCoordinates? get pickedCoordinates => _pickedCoordinates;
  LocationServiceException? get locationError => _locationError;

  // ── Memuat daftar lokasi ──

  Future<void> loadLocations() async {
    // 1. Masuk loading state
    _status = ViewStatus.loading;
    notifyListeners();

    try {
      // 2. Ambil daftar dari repository
      _locations = await _repository.fetchAll();
      _status = ViewStatus.success;
    } catch (e) {
      // 3. Gagal: simpan pesan untuk ErrorView
      _errorMessage = e.toString();
      _status = ViewStatus.error;
    }
    notifyListeners();
  }

  // ── Validasi nama ──

  /// [exceptId]: id lokasi yang sedang diubah (namanya sendiri boleh dipakai).
  bool isNameTaken(String name, {String? exceptId}) =>
      _repository.isNameTaken(name, exceptId: exceptId);

  /// Lokasi milik sebuah sesi (untuk banner, detail, dan riwayat sesi).
  Location? findById(String id) => _repository.findById(id);

  /// Nama lokasi dari id; cadangan jika lokasi tidak ditemukan.
  String nameOf(String id) => findById(id)?.name ?? 'Lokasi tidak dikenal';

  // ── Menyimpan lokasi baru (Create) ──

  Future<Location?> addLocation(String name, String note) => _save(
    () => _repository.add(
      name: name,
      note: note,
      latitude: _pickedCoordinates?.latitude,
      longitude: _pickedCoordinates?.longitude,
    ),
  );

  // ── Mengubah lokasi (Update) ──

  /// Menyimpan perubahan nama, catatan, dan koordinat [original].
  /// Koordinat = hasil GPS terbaru, atau koordinat lama jika tidak diambil ulang.
  Future<Location?> updateLocation(
    Location original,
    String name,
    String note,
  ) => _save(
    () => _repository.update(
      original.id,
      name: name,
      note: note,
      latitude: _pickedCoordinates?.latitude,
      longitude: _pickedCoordinates?.longitude,
    ),
  );

  /// Alur simpan bersama Tambah & Ubah: loading → simpan → muat ulang daftar.
  Future<Location?> _save(Future<Location> Function() action) async {
    // 1. Mulai proses: tombol Simpan menampilkan loading
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      // 2. Simpan lewat repository
      final saved = await action();
      // 3. Berhasil: muat ulang daftar agar layar Daftar & Detail ikut berubah
      _locations = await _repository.fetchAll();
      _status = ViewStatus.success;
      return saved;
    } on LocationException catch (e) {
      // Gagal karena aturan data (misal nama sudah ada)
      _saveError = e.message;
      return null;
    } catch (_) {
      // Gagal karena hal lain yang tidak terduga
      _saveError = 'Lokasi gagal disimpan. Coba lagi.';
      return null;
    } finally {
      // 4. Proses selesai (berhasil atau gagal): matikan loading
      _isSaving = false;
      notifyListeners();
    }
  }

  // ── Menghapus lokasi (Delete) ──

  /// Menghapus [location]. Ditolak jika lokasi sudah punya sesi jualan
  /// ([hasSessionHistory], dari `SessionViewModel.hasSessionsAt`), agar
  /// riwayat penjualan & pengeluaran lama tidak rusak (FR-01, NFR-05).
  /// true jika terhapus; jika gagal, pesannya ada di [deleteError].
  Future<bool> deleteLocation(
    Location location, {
    required bool hasSessionHistory,
  }) async {
    _deleteError = null;
    if (hasSessionHistory) {
      _deleteError = cannotDeleteMessage(location);
      notifyListeners();
      return false;
    }

    try {
      await _repository.delete(location.id);
      _locations = await _repository.fetchAll();
      return true;
    } on LocationInUseException {
      // Mode server: sesi lokasi ini tercatat di server (409), walau belum
      // terlihat di riwayat sesi aplikasi
      _deleteError = cannotDeleteMessage(location);
      return false;
    } on LocationException catch (e) {
      _deleteError = e.message;
      return false;
    } catch (_) {
      _deleteError = 'Lokasi gagal dihapus. Coba lagi.';
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Pesan untuk lokasi yang sudah punya sesi (tidak boleh dihapus).
  static String cannotDeleteMessage(Location location) =>
      'Lokasi "${location.name}" tidak dapat dihapus karena sudah punya '
      'riwayat sesi jualan. Riwayat penjualan dan pengeluarannya tetap '
      'disimpan.';

  /// Menghapus pesan gagal lama saat form dibuka lagi.
  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  // ── Koordinat GPS (FR-02) ──

  /// Mengambil koordinat GPS saat ini untuk form lokasi.
  ///
  /// true jika berhasil. Jika gagal, [locationError] berisi jenis & pesannya
  /// (GPS mati, izin ditolak, izin ditolak permanen, atau waktu habis).
  Future<bool> takeCurrentLocation() async {
    // Cegah ketukan ganda selama GPS masih mencari
    if (_isLocating) return false;

    // 1. Mulai: tombol GPS menampilkan loading
    _isLocating = true;
    _locationError = null;
    notifyListeners();

    try {
      // 2. Ambil koordinat lewat service (izin GPS diurus service)
      _pickedCoordinates = await _locationService.getCurrentLocation();
      return true;
    } on LocationServiceException catch (e) {
      // Gagal karena GPS/izin: simpan agar View bisa memberi tindakan yang pas
      _locationError = e;
      return false;
    } catch (_) {
      _locationError = const LocationServiceException(
        LocationErrorCode.unknown,
        'Gagal mengambil lokasi perangkat. Silakan coba lagi.',
      );
      return false;
    } finally {
      // 3. Selesai (berhasil atau gagal): matikan loading
      _isLocating = false;
      notifyListeners();
    }
  }

  /// Membuka pengaturan GPS perangkat (saat GPS mati).
  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  /// Membuka pengaturan aplikasi (saat izin lokasi ditolak permanen).
  Future<void> openAppSettings() => _locationService.openAppSettings();

  // ── Google Maps (FR-04) ──

  /// Membuka petunjuk arah ke [location] di Google Maps.
  /// false jika gagal (misal tidak ada aplikasi peta/browser).
  Future<bool> openDirections(Location location) async {
    try {
      return await _mapsService.openDirections(location);
    } catch (e) {
      AppLogger.error('Gagal membuka Google Maps', tag: 'lokasi', error: e);
      return false;
    }
  }

  /// Menyiapkan form saat dibuka (dari tab Lokasi maupun modul lain):
  /// pesan gagal dikosongkan, koordinat diisi dari [editing] (mode Ubah)
  /// atau dikosongkan (mode Tambah).
  void resetForm({Location? editing}) {
    _saveError = null;
    _locationError = null;
    _pickedCoordinates = (editing != null && editing.hasCoordinate)
        ? LocationCoordinates(
            latitude: editing.latitude!,
            longitude: editing.longitude!,
          )
        : null;
    notifyListeners();
  }
}
