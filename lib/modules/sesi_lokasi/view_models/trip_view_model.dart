import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';
import 'package:lapakpindah/core/services/location_service.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/auth/view_models/auth_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/route_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';

/// Tahap perjalanan ke lokasi lapak (FR-04).
enum TripStatus {
  /// Tidak ada perjalanan.
  idle,

  /// Tombol Rute baru ditekan: minta izin, ambil posisi, hitung rute.
  starting,

  /// Sedang menuju lokasi: titik biru & garis rute ikut diperbarui.
  enRoute,

  /// Sudah tiba di lokasi. GPS berhenti, garis rute hilang.
  arrived,
}

/// Perjalanan dari posisi pengguna ke sebuah lokasi lapak (FR-04).
///
/// Hanya ada SATU perjalanan di seluruh aplikasi. Detail Lokasi, Daftar
/// Lokasi, dan Beranda membaca ViewModel yang sama, jadi memulai,
/// menghentikan, atau tiba di satu layar langsung terlihat di layar lain.
///
/// Alur: idle → starting → enRoute → arrived → idle.
/// - [start]: minta izin lokasi, ambil posisi, hitung rute (OSRM; gagal →
///   garis lurus), lalu pantau GPS.
/// - Setiap posisi baru: jarak ke lapak ≤ [arrivalRadiusMeters] → tiba.
///   Rute dihitung ulang paling cepat tiap [rerouteInterval] dan hanya jika
///   sudah bergerak ≥ [rerouteDistanceMeters].
/// - [stop]: tombol "Hentikan rute" / "Selesai".
///
/// Perjalanan otomatis selesai jika lapak dibuka, lokasi tujuan dihapus,
/// atau pengguna keluar akun. GPS berhenti saat aplikasi di latar belakang
/// dan lanjut lagi saat aplikasi dibuka.
class TripViewModel extends ChangeNotifier with WidgetsBindingObserver {
  TripViewModel({
    LocationService? locationService,
    RouteService? routeService,
    SessionViewModel? sessions,
    LocationViewModel? locations,
    AuthViewModel? auth,
    DateTime Function()? clock,
  }) : _locationService = locationService ?? const LocationService(),
       _routeService = routeService ?? RouteService(),
       _sessionVm = sessions,
       _locationVm = locations,
       _authVm = auth,
       _clock = clock ?? DateTime.now {
    _sessionVm?.addListener(_onSessionsChanged);
    _locationVm?.addListener(_onLocationsChanged);
    _authVm?.addListener(_onAuthChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  // ── Aturan perjalanan ──

  /// Dianggap sudah tiba jika jarak ke lapak ≤ 60 m: sama dengan lingkaran
  /// area lapak di peta.
  static const arrivalRadiusMeters = 60.0;

  /// Rute dihitung ulang hanya jika sudah bergerak sejauh ini dari titik
  /// awal rute terakhir…
  static const rerouteDistanceMeters = 50.0;

  /// …dan paling cepat sekali dalam selang ini (server OSRM tidak boleh
  /// dipanggil terlalu sering).
  static const rerouteInterval = Duration(seconds: 30);

  /// GPS mengirim posisi baru setiap bergerak sejauh ini (meter).
  static const gpsDistanceFilterMeters = 10;

  // ── Sumber data ──
  final LocationService _locationService;
  final RouteService _routeService;
  final SessionViewModel? _sessionVm;
  final LocationViewModel? _locationVm;
  final AuthViewModel? _authVm;
  final DateTime Function() _clock;

  // ── State untuk UI ──
  TripStatus _status = TripStatus.idle;
  Location? _target;
  LatLng? _position;
  RouteResult? _route;
  LocationServiceException? _startError;

  // ── State internal ──
  StreamSubscription<LocationCoordinates>? _gps;

  /// Nomor perjalanan. Naik setiap perjalanan dimulai/dihentikan, agar hasil
  /// async dari perjalanan lama (GPS/rute yang telat datang) diabaikan.
  int _run = 0;
  LatLng? _routeOrigin;
  DateTime? _routedAt;
  bool _isRouting = false;
  bool _inForeground = true;

  // ── Getter untuk UI ──
  TripStatus get status => _status;

  /// Lokasi tujuan; null jika tidak ada perjalanan.
  Location? get target => _target;

  /// Posisi pengguna terakhir (titik biru).
  LatLng? get position => _position;

  /// Garis rute; null saat masih dihitung atau sudah tiba.
  RouteResult? get route => _route;

  /// Penyebab [start] gagal (GPS mati / izin ditolak / waktu habis).
  LocationServiceException? get startError => _startError;

  bool get isActive => _status != TripStatus.idle;

  /// true jika perjalanan (apa pun tahapnya) menuju [locationId].
  bool isTargetOf(String locationId) => isActive && _target?.id == locationId;

  /// true jika sedang dalam perjalanan ke [locationId] (belum tiba):
  /// chip "Menuju ke sini" di kartu lokasi.
  bool isHeadingTo(String locationId) =>
      _target?.id == locationId &&
      (_status == TripStatus.starting || _status == TripStatus.enRoute);

  /// Pesan [startError] untuk pengguna, khusus konteks rute.
  String? get startErrorMessage => switch (_startError?.code) {
    null => null,
    LocationErrorCode.serviceDisabled =>
      'GPS HP mati. Nyalakan GPS untuk melihat rute.',
    LocationErrorCode.permissionDenied =>
      'Izin lokasi ditolak. Izinkan akses lokasi untuk melihat rute.',
    LocationErrorCode.permissionDeniedForever =>
      'Izin lokasi ditolak permanen. Buka Pengaturan aplikasi untuk '
          'mengizinkannya.',
    LocationErrorCode.timeout =>
      'Posisi kamu belum ditemukan. Pastikan kamu di area terbuka, lalu '
          'coba lagi.',
    LocationErrorCode.unknown =>
      'Gagal mengambil posisi kamu. Silakan coba lagi.',
  };

  // ── Event dari View ──

  /// Memulai perjalanan ke [target] (tombol "Rute ke lokasi").
  ///
  /// Perjalanan lama (jika ada) diganti. true jika berhasil; jika gagal,
  /// [startError] berisi penyebabnya. Ditolak (false) jika lokasi belum
  /// punya koordinat atau masih ada lapak yang buka.
  Future<bool> start(Location target) async {
    if (!target.hasCoordinate || _sessionVm?.activeSession != null) {
      return false;
    }

    // 1. Mulai: tombol menampilkan "Menghitung rute…"
    final run = _clear();
    _target = target;
    _status = TripStatus.starting;
    notifyListeners();

    try {
      // 2. Izin lokasi + posisi sekarang (izin diurus LocationService)
      final now = await _locationService.getCurrentLocation();
      if (run != _run) return false;
      final here = LatLng(now.latitude, now.longitude);
      _position = here;

      // 3. Ternyata sudah di lokasi → langsung tiba
      if (_hasArrived(here)) {
        _arrive();
        return true;
      }

      // 4. Hitung rute, lalu pantau GPS sampai tiba
      await _updateRoute(run, here);
      if (run != _run) return false;
      _status = TripStatus.enRoute;
      notifyListeners();
      _listenGps(run);
      return true;
    } on LocationServiceException catch (e) {
      return _failStart(run, e);
    } catch (_) {
      return _failStart(
        run,
        const LocationServiceException(
          LocationErrorCode.unknown,
          'Gagal mengambil lokasi perangkat. Silakan coba lagi.',
        ),
      );
    }
  }

  /// Mengakhiri perjalanan (tombol "Hentikan rute" / "Selesai").
  void stop() {
    if (!isActive) return;
    _clear();
    notifyListeners();
  }

  /// Membuka pengaturan GPS perangkat (saat GPS mati).
  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  /// Membuka pengaturan aplikasi (saat izin lokasi ditolak permanen).
  Future<void> openAppSettings() => _locationService.openAppSettings();

  // ── Proses internal ──

  LatLng get _targetPoint => LatLng(_target!.latitude!, _target!.longitude!);

  bool _hasArrived(LatLng here) =>
      straightDistance(here, _targetPoint) <= arrivalRadiusMeters;

  /// Menghapus perjalanan & menghentikan GPS. Mengembalikan nomor
  /// perjalanan baru.
  int _clear() {
    _stopGps();
    _status = TripStatus.idle;
    _target = null;
    _position = null;
    _route = null;
    _startError = null;
    _routeOrigin = null;
    _routedAt = null;
    _isRouting = false;
    return ++_run;
  }

  bool _failStart(int run, LocationServiceException error) {
    if (run != _run) return false;
    _clear();
    _startError = error;
    notifyListeners();
    return false;
  }

  void _arrive() {
    _stopGps();
    _status = TripStatus.arrived;
    _route = null;
    notifyListeners();
  }

  /// Meminta rute dari [here] ke lapak. Tidak pernah gagal: RouteService
  /// memberi garis lurus jika rute jalan tidak dapat dimuat.
  Future<void> _updateRoute(int run, LatLng here) async {
    _isRouting = true;
    _routeOrigin = here;
    _routedAt = _clock();
    final route = await _routeService.route(here, _targetPoint);
    if (run != _run) return;
    _isRouting = false;
    _route = route;
    notifyListeners();
  }

  void _listenGps(int run) {
    if (!_inForeground || _gps != null) return;
    _gps = _locationService
        .watchLocation(distanceFilterMeters: gpsDistanceFilterMeters)
        .listen(
          (c) => _onPosition(run, LatLng(c.latitude, c.longitude)),
          // GPS terputus sebentar: tetap pakai posisi terakhir
          onError: (Object e) =>
              AppLogger.info('GPS perjalanan terputus', tag: 'rute', data: e),
        );
  }

  void _stopGps() {
    _gps?.cancel();
    _gps = null;
  }

  /// Posisi baru dari GPS saat sedang menuju lokasi.
  void _onPosition(int run, LatLng here) {
    if (run != _run || _status != TripStatus.enRoute) return;
    _position = here;

    if (_hasArrived(here)) {
      _arrive();
      return;
    }

    // Garis lurus ikut titik biru (dihitung di HP, tanpa internet)
    if (_route?.isStraightLine ?? false) {
      _route = RouteResult.straight(here, _targetPoint);
    }
    notifyListeners();

    if (_shouldReroute(here)) unawaited(_updateRoute(run, here));
  }

  bool _shouldReroute(LatLng here) =>
      !_isRouting &&
      _routeOrigin != null &&
      straightDistance(_routeOrigin!, here) >= rerouteDistanceMeters &&
      _clock().difference(_routedAt!) >= rerouteInterval;

  // ── Aturan otomatis dari modul lain ──

  /// Lapak dibuka (dari mana pun) → perjalanan selesai.
  void _onSessionsChanged() {
    if (isActive && _sessionVm!.activeSession != null) stop();
  }

  /// Lokasi tujuan dihapus → selesai. Koordinat diubah → rute dihitung ulang.
  void _onLocationsChanged() {
    final locations = _locationVm!;
    final target = _target;
    if (!isActive || target == null) return;
    if (locations.status != ViewStatus.success) return;

    final latest = locations.findById(target.id);
    if (latest == null || !latest.hasCoordinate) {
      stop();
      return;
    }
    if (latest.latitude == target.latitude &&
        latest.longitude == target.longitude) {
      if (latest.name != target.name) {
        _target = latest; // nama diubah: tampilan ikut berubah
        notifyListeners();
      }
      return;
    }

    _target = latest;
    final here = _position;
    // Masih "starting": start() akan memakai koordinat baru
    if (_status == TripStatus.starting || here == null) return;
    if (_hasArrived(here)) {
      _arrive();
      return;
    }
    _status = TripStatus.enRoute;
    _route = null;
    notifyListeners();
    unawaited(_updateRoute(_run, here));
    _listenGps(_run);
  }

  /// Keluar akun → perjalanan dihapus agar tidak terbawa ke akun lain.
  void _onAuthChanged() {
    if (isActive && !_authVm!.isLoggedIn) stop();
  }

  /// GPS berhenti saat aplikasi di latar belakang (hemat baterai) dan lanjut
  /// saat aplikasi dibuka lagi.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _inForeground = false;
        _stopGps();
      case AppLifecycleState.resumed:
        _inForeground = true;
        if (_status == TripStatus.enRoute) _listenGps(_run);
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break; // inactive: misal dialog izin tampil sebentar
    }
  }

  @override
  void dispose() {
    _run++; // hasil async yang telat datang diabaikan
    _stopGps();
    WidgetsBinding.instance.removeObserver(this);
    _sessionVm?.removeListener(_onSessionsChanged);
    _locationVm?.removeListener(_onLocationsChanged);
    _authVm?.removeListener(_onAuthChanged);
    super.dispose();
  }
}
