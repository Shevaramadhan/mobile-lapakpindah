import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class LocationMap extends StatefulWidget {
  const LocationMap({
    super.key,
    required this.latitude,
    required this.longitude,
    this.userPosition,
    this.routePoints,
    this.routeIsStraight = false,
  });

  final double latitude;
  final double longitude;

  final LatLng? userPosition;

  final List<LatLng>? routePoints;

  final bool routeIsStraight;

  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {

  static const double _initialZoom = 16;

  static const double _userZoom = 17;

  static const Color _userColor = Color(0xFF1A73E8);

  final _mapController = MapController();

  LatLng get _lapakPoint => LatLng(widget.latitude, widget.longitude);

  CameraFit get _fitAll => CameraFit.coordinates(
    coordinates: [
      _lapakPoint,
      if (widget.userPosition != null) widget.userPosition!,
      ...?widget.routePoints,
    ],
    padding: const EdgeInsets.all(40),
    maxZoom: 17,
  );

  @override
  void didUpdateWidget(LocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final userAppeared =
        oldWidget.userPosition == null && widget.userPosition != null;
    final routeAppeared =
        oldWidget.routePoints == null && widget.routePoints != null;
    final userGone =
        oldWidget.userPosition != null && widget.userPosition == null;

    if (userAppeared || routeAppeared) {
      _afterFrame(() => _mapController.fitCamera(_fitAll));
    } else if (userGone) {
      _afterFrame(_recenter);
    }
  }

  void _afterFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _recenter() => _mapController.move(_lapakPoint, _initialZoom);

  @override
  Widget build(BuildContext context) {

    final colorScheme = Theme.of(context).colorScheme;
    final user = widget.userPosition;
    final route = widget.routePoints;

    return Stack(
      children: [

        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _lapakPoint,
            initialZoom: _initialZoom,

            initialCameraFit: user == null ? null : _fitAll,
          ),
          children: [

            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',

              userAgentPackageName: 'com.example.lapakpindah',
            ),

            CircleLayer(
              circles: [
                CircleMarker(
                  point: _lapakPoint,
                  radius: 60,
                  useRadiusInMeter: true,
                  color: colorScheme.primary.withValues(alpha: 0.2),
                  borderColor: colorScheme.primary.withValues(alpha: 0.4),
                  borderStrokeWidth: 1,
                ),
              ],
            ),

            if (route != null && route.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: route,
                    strokeWidth: 5,
                    color: colorScheme.primary,
                    borderStrokeWidth: 1.5,
                    borderColor: Colors.white,
                    pattern: widget.routeIsStraight
                        ? StrokePattern.dashed(segments: const [12, 8])
                        : const StrokePattern.solid(),
                  ),
                ],
              ),

            MarkerLayer(
              markers: [
                Marker(
                  point: _lapakPoint,
                  width: 40,
                  height: 40,
                  alignment: Alignment.topCenter,
                  child: Icon(
                    Icons.location_on,
                    color: colorScheme.primary,
                    size: 40,
                  ),
                ),
                if (user != null)
                  Marker(
                    point: user,
                    width: 22,
                    height: 22,
                    child: Semantics(
                      label: 'Posisi kamu',
                      child: Container(
                        decoration: BoxDecoration(
                          color: _userColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            Align(
              alignment: Alignment.bottomRight,
              child: Container(
                color: colorScheme.surface.withValues(alpha: 0.8),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  '© OpenStreetMap contributors',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontSize: 10),
                ),
              ),
            ),
          ],
        ),

        Positioned(
          top: 8,
          right: 8,
          child: Column(
            children: user == null
                ? [
                    _MapButton(
                      tooltip: 'Kembali ke titik lapak',
                      icon: Icons.my_location,
                      onPressed: _recenter,
                    ),
                  ]
                : [
                    _MapButton(
                      tooltip: 'Posisi saya',
                      icon: Icons.my_location,
                      onPressed: () => _mapController.move(user, _userZoom),
                    ),
                    const SizedBox(height: 8),
                    _MapButton(
                      tooltip: 'Lihat seluruh rute',
                      icon: Icons.zoom_out_map,
                      onPressed: () => _mapController.fitCamera(_fitAll),
                    ),
                  ],
          ),
        ),
      ],
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      shape: CircleBorder(side: BorderSide(color: colorScheme.outlineVariant)),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: colorScheme.onSurfaceVariant),
      ),
    );
  }
}
