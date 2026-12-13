import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';

class LocationViewModel extends ChangeNotifier {

  LocationViewModel({
    LocationRepository? repository,
    LocationService? locationService,
  }) : _repository = repository ?? LocationRepository(),
       _locationService = locationService ?? const LocationService();
  final LocationRepository _repository;

  final LocationService _locationService;

  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<Location> _locations = [];

  bool _isSaving = false;
  String? _saveError;

  String? _deleteError;

  bool _isLocating = false;
  LocationCoordinates? _pickedCoordinates;
  LocationServiceException? _locationError;

  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<Location> get locations => _locations;
  bool get isSaving => _isSaving;
  String? get saveError => _saveError;
  String? get deleteError => _deleteError;
  bool get isLocating => _isLocating;
  LocationCoordinates? get pickedCoordinates => _pickedCoordinates;
  LocationServiceException? get locationError => _locationError;

  Future<void> loadLocations() async {

    _status = ViewStatus.loading;
    notifyListeners();

    try {

      _locations = await _repository.fetchAll();
      _status = ViewStatus.success;
    } catch (e) {

      _errorMessage = e.toString();
      _status = ViewStatus.error;
    }
    notifyListeners();
  }

  bool isNameTaken(String name, {String? exceptId}) =>
      _repository.isNameTaken(name, exceptId: exceptId);

  Location? findById(String id) => _repository.findById(id);

  String nameOf(String id) => findById(id)?.name ?? 'Lokasi tidak dikenal';

  Future<Location?> addLocation(String name, String note) => _save(
    () => _repository.add(
      name: name,
      note: note,
      latitude: _pickedCoordinates?.latitude,
      longitude: _pickedCoordinates?.longitude,
    ),
  );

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

  Future<Location?> _save(Future<Location> Function() action) async {

    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {

      final saved = await action();

      _locations = await _repository.fetchAll();
      _status = ViewStatus.success;
      return saved;
    } on LocationException catch (e) {

      _saveError = e.message;
      return null;
    } catch (_) {

      _saveError = 'Lokasi gagal disimpan. Coba lagi.';
      return null;
    } finally {

      _isSaving = false;
      notifyListeners();
    }
  }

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

  static String cannotDeleteMessage(Location location) =>
      'Lokasi "${location.name}" tidak dapat dihapus karena sudah punya '
      'riwayat sesi jualan. Riwayat penjualan dan pengeluarannya tetap '
      'disimpan.';

  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  Future<bool> takeCurrentLocation() async {

    if (_isLocating) return false;

    _isLocating = true;
    _locationError = null;
    notifyListeners();

    try {

      _pickedCoordinates = await _locationService.getCurrentLocation();
      return true;
    } on LocationServiceException catch (e) {

      _locationError = e;
      return false;
    } catch (_) {
      _locationError = const LocationServiceException(
        LocationErrorCode.unknown,
        'Gagal mengambil lokasi perangkat. Silakan coba lagi.',
      );
      return false;
    } finally {

      _isLocating = false;
      notifyListeners();
    }
  }

  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<void> openAppSettings() => _locationService.openAppSettings();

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
