import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';

/// Garis rute dari posisi pengguna ke lokasi lapak (FR-04).
class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceMeters,
    this.durationSeconds,
    this.isStraightLine = false,
  });

  /// Garis lurus dari [from] ke [to]: cadangan saat rute jalan gagal dimuat.
  /// Jaraknya dihitung di HP, tanpa internet.
  factory RouteResult.straight(LatLng from, LatLng to) => RouteResult(
    points: [from, to],
    distanceMeters: straightDistance(from, to),
    isStraightLine: true,
  );

  /// Titik-titik garis rute, dari posisi pengguna sampai lokasi lapak.
  final List<LatLng> points;

  /// Panjang rute (meter).
  final double distanceMeters;

  /// Perkiraan waktu tempuh (detik); null untuk garis lurus.
  final double? durationSeconds;

  /// true = garis lurus (rute jalan tidak dapat dimuat).
  final bool isStraightLine;
}

/// Jarak garis lurus antara dua titik (meter).
double straightDistance(LatLng from, LatLng to) =>
    const Distance().as(LengthUnit.Meter, from, to);

/// Service rute jalan memakai OSRM (gratis, tanpa API key) (FR-04).
///
/// Data jalannya dari OpenStreetMap, sama dengan gambar peta `LocationMap`.
/// Server umum OSRM hanya punya rute mobil, jadi waktu tempuh adalah
/// perkiraan. Jika server gagal, lambat, atau tidak ada internet, hasilnya
/// garis lurus ([RouteResult.straight]) agar peta tidak pernah kosong.
class RouteService {
  RouteService({
    http.Client? client,
    this.baseUrl = defaultBaseUrl,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  static const defaultBaseUrl = 'https://router.project-osrm.org';

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  /// Rute dari [from] (posisi pengguna) ke [to] (lokasi lapak).
  /// Tidak pernah gagal: jika rute jalan tidak dapat dimuat → garis lurus.
  Future<RouteResult> route(LatLng from, LatLng to) async {
    // Format OSRM: bujur,lintang (longitude dulu)
    final uri = Uri.parse(
      '$baseUrl/route/v1/driving/'
      '${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
    ).replace(queryParameters: {'overview': 'full', 'geometries': 'geojson'});

    try {
      final response = await _client
          .get(uri, headers: const {'User-Agent': 'LapakPindah/1.0'})
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw FormatException('HTTP ${response.statusCode}');
      }
      return _parse(jsonDecode(response.body));
    } catch (e) {
      AppLogger.info(
        'Rute jalan gagal dimuat, memakai garis lurus',
        tag: 'rute',
        data: e,
      );
      return RouteResult.straight(from, to);
    }
  }

  /// Jawaban OSRM → [RouteResult]. Format tidak sesuai → FormatException.
  static RouteResult _parse(Object? body) {
    if (body is! Map<String, dynamic> || body['code'] != 'Ok') {
      throw const FormatException('Jawaban OSRM tidak valid');
    }
    final routes = body['routes'];
    if (routes is! List || routes.isEmpty) {
      throw const FormatException('Rute tidak ditemukan');
    }
    final route = routes.first as Map<String, dynamic>;
    final coordinates =
        (route['geometry'] as Map<String, dynamic>)['coordinates'] as List;
    final points = [
      for (final c in coordinates.cast<List<dynamic>>())
        LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    ];
    if (points.length < 2) {
      throw const FormatException('Garis rute kosong');
    }
    return RouteResult(
      points: points,
      distanceMeters: (route['distance'] as num).toDouble(),
      durationSeconds: (route['duration'] as num).toDouble(),
    );
  }
}
