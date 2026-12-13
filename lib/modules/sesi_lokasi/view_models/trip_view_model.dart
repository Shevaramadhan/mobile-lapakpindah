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

enum TripStatus {

  idle,

  starting,

  enRoute,

  arrived,
}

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

  static const arrivalRadiusMeters = 60.0;

  static const rerouteDistanceMeters = 50.0;

  static const rerouteInterval = Duration(seconds: 30);

  static const gpsDistanceFilterMeters = 10;

  final LocationService _locationService;
  final RouteService _routeService;
  final SessionViewModel? _sessionVm;
  final LocationViewModel? _locationVm;
  final AuthViewModel? _authVm;
  final DateTime Function() _clock;

  TripStatus _status = TripStatus.idle;
  Location? _target;
  LatLng? _position;
  RouteResult? _route;
  LocationServiceException? _startError;

  StreamSubscription<LocationCoordinates>? _gps;

  int _run = 0;
  LatLng? _routeOrigin;
  DateTime? _routedAt;
  bool _isRouting = false;
  bool _inForeground = true;

  TripStatus get status => _status;

  Location? get target => _target;

  LatLng? get position => _position;

  RouteResult? get route => _route;

  LocationServiceException? get startError => _startError;

  bool get isActive => _status != TripStatus.idle;

  bool isTargetOf(String locationId) => isActive && _target?.id == locationId;

  bool isHeadingTo(String locationId) =>
      _target?.id == locationId &&
      (_status == TripStatus.starting || _status == TripStatus.enRoute);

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

  Future<bool> start(Location target) async {
    if (!target.hasCoordinate || _sessionVm?.activeSession != null) {
      return false;
    }

    final run = _clear();
    _target = target;
    _status = TripStatus.starting;
    notifyListeners();

    try {

      final now = await _locationService.getCurrentLocation();
      if (run != _run) return false;
      final here = LatLng(now.latitude, now.longitude);
      _position = here;

      if (_hasArrived(here)) {
        _arrive();
        return true;
      }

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

  void stop() {
    if (!isActive) return;
    _clear();
    notifyListeners();
  }

  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<void> openAppSettings() => _locationService.openAppSettings();

  LatLng get _targetPoint => LatLng(_target!.latitude!, _target!.longitude!);

  bool _hasArrived(LatLng here) =>
      straightDistance(here, _targetPoint) <= arrivalRadiusMeters;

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

          onError: (Object e) =>
              AppLogger.info('GPS perjalanan terputus', tag: 'rute', data: e),
        );
  }

  void _stopGps() {
    _gps?.cancel();
    _gps = null;
  }

  void _onPosition(int run, LatLng here) {
    if (run != _run || _status != TripStatus.enRoute) return;
    _position = here;

    if (_hasArrived(here)) {
      _arrive();
      return;
    }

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

  void _onSessionsChanged() {
    if (isActive && _sessionVm!.activeSession != null) stop();
  }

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
        _target = latest;
        notifyListeners();
      }
      return;
    }

    _target = latest;
    final here = _position;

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

  void _onAuthChanged() {
    if (isActive && !_authVm!.isLoggedIn) stop();
  }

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
        break;
    }
  }

  @override
  void dispose() {
    _run++;
    _stopGps();
    WidgetsBinding.instance.removeObserver(this);
    _sessionVm?.removeListener(_onSessionsChanged);
    _locationVm?.removeListener(_onLocationsChanged);
    _authVm?.removeListener(_onAuthChanged);
    super.dispose();
  }
}
