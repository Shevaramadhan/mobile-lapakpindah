import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';

class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceMeters,
    this.durationSeconds,
    this.isStraightLine = false,
  });

  factory RouteResult.straight(LatLng from, LatLng to) => RouteResult(
    points: [from, to],
    distanceMeters: straightDistance(from, to),
    isStraightLine: true,
  );

  final List<LatLng> points;

  final double distanceMeters;

  final double? durationSeconds;

  final bool isStraightLine;
}

double straightDistance(LatLng from, LatLng to) =>
    const Distance().as(LengthUnit.Meter, from, to);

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

  Future<RouteResult> route(LatLng from, LatLng to) async {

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
