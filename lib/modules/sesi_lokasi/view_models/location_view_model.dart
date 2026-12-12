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

  /// Google Maps: buka rute & bagikan link (FR-04).
  final MapsService _mapsService;

  // ── State daftar lokasi ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<Location> _locations = [];

  // ── State proses simpan (form tambah lokasi) ──
  bool _isSaving = false;
  String? _saveError;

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

  bool isNameTaken(String name) => _repository.isNameTaken(name);

  /// Lokasi milik sebuah sesi (untuk banner, detail, dan riwayat sesi).
  Location? findById(String id) => _repository.findById(id);

  /// Nama lokasi dari id; cadangan jika lokasi tidak ditemukan.
  String nameOf(String id) => findById(id)?.name ?? 'Lokasi tidak dikenal';

  // ── Menyimpan lokasi baru ──

  Future<Location?> addLocation(String name, String note) async {
    // 1. Mulai proses: tombol Simpan menampilkan loading
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      // 2. Simpan lewat repository
      final saved = await _repository.add(
        name: name,
        note: note,
        latitude: _pickedCoordinates?.latitude,
        longitude: _pickedCoordinates?.longitude,
      );
      // 3. Berhasil: muat ulang daftar agar layar Daftar ikut berubah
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

  /// Membagikan nama [location] + link Google Maps (misal ke WhatsApp).
  /// false jika lembar Bagikan gagal dibuka.
  Future<bool> shareLocation(Location location) async {
    try {
      await _mapsService.shareLocation(location);
      return true;
    } catch (e) {
      AppLogger.error('Gagal membagikan lokasi', tag: 'lokasi', error: e);
      return false;
    }
  }

  /// Mengosongkan isian form sebelumnya (pesan gagal & koordinat) saat form
  /// Tambah Lokasi dibuka, dari tab Lokasi maupun dari modul lain.
  void resetForm() {
    _saveError = null;
    _pickedCoordinates = null;
    _locationError = null;
    notifyListeners();
  }
}
