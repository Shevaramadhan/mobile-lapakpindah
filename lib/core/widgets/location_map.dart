import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Peta sebuah lokasi memakai OpenStreetMap (gratis, tanpa API key).
///
/// Widget BERSAMA: dipakai Beranda dan bisa dipakai modul lain.
/// Widget ini hanya MENAMPILKAN koordinat yang diberikan lewat parameter;
/// tidak mengakses GPS sendiri.
///
/// Opsional (rute ke lokasi, FR-04): [userPosition] = titik biru posisi
/// pengguna, [routePoints] = garis rute ke lapak (putus-putus jika
/// [routeIsStraight]). Saat posisi pengguna muncul, peta otomatis
/// menyesuaikan agar posisi pengguna dan lapak sama-sama terlihat.
///
/// Butuh koneksi internet untuk memuat gambar peta (tile).
/// Tombol di kanan atas: tanpa posisi pengguna → kembali ke titik lapak;
/// dengan posisi pengguna → "Posisi saya" (zoom ke titik biru) dan
/// "Lihat seluruh rute" (posisi pengguna + lapak).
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

  /// Posisi pengguna (titik biru); null = tidak ditampilkan.
  final LatLng? userPosition;

  /// Garis rute dari posisi pengguna ke lapak; null = tanpa garis.
  final List<LatLng>? routePoints;

  /// true = garis lurus putus-putus (rute jalan tidak dapat dimuat).
  final bool routeIsStraight;

  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {
  // ── Pengaturan peta ──
  static const double _initialZoom = 16;

  /// Zoom saat tombol "Posisi saya" ditekan (cukup dekat untuk melihat jalan).
  static const double _userZoom = 17;

  /// Warna titik posisi pengguna: biru, seperti umumnya aplikasi peta.
  static const Color _userColor = Color(0xFF1A73E8);

  /// Controller untuk menggerakkan peta dari kode (tombol "kembali ke lapak").
  final _mapController = MapController();

  LatLng get _lapakPoint => LatLng(widget.latitude, widget.longitude);

  /// Tampilan yang memuat lapak, posisi pengguna, dan seluruh garis rute.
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

    // Digerakkan setelah frame: peta tidak boleh diubah saat sedang dibangun.
    // Garis rute yang dihitung ulang di perjalanan TIDAK menggeser peta,
    // agar tidak mengganggu pengguna yang sedang menggeser peta sendiri.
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

  /// Menggeser peta kembali ke titik lapak.
  void _recenter() => _mapController.move(_lapakPoint, _initialZoom);

  @override
  Widget build(BuildContext context) {
    // Warna diambil dari tema (app_theme.dart)
    final colorScheme = Theme.of(context).colorScheme;
    final user = widget.userPosition;
    final route = widget.routePoints;

    return Stack(
      children: [
        // ── Peta ──
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _lapakPoint,
            initialZoom: _initialZoom,
            // Dibuka saat perjalanan berjalan: langsung tampilkan semuanya
            initialCameraFit: user == null ? null : _fitAll,
          ),
          children: [
            // 1. Gambar peta dari server OpenStreetMap
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              // Wajib menurut kebijakan OSM: identitas aplikasi
              userAgentPackageName: 'com.example.lapakpindah',
            ),

            // 2. Lingkaran area di sekitar lapak (radius 60 meter)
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

            // 3. Garis rute ke lapak (FR-04); putus-putus = garis lurus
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

            // 4. Pin lapak (ujung bawah pin tepat di titik koordinat)
            //    + titik biru posisi pengguna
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

            // 5. Atribusi sumber peta (wajib menurut lisensi OSM).
            //    Dibuat sendiri agar terpotong rapi di layar sempit,
            //    karena SimpleAttributionWidget bawaan bisa overflow.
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

        // ── Tombol peta (kanan atas) ──
        // Tanpa posisi pengguna: kembali ke titik lapak.
        // Saat perjalanan: "Posisi saya" & "Lihat seluruh rute".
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

/// Tombol bulat kecil di atas peta.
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
