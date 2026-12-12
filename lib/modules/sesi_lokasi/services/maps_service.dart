import 'package:url_launcher/url_launcher.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';

/// Membuka sebuah alamat web/aplikasi; true jika berhasil dibuka.
typedef UrlOpener = Future<bool> Function(Uri uri);

/// Service Google Maps untuk petunjuk arah ke lokasi lapak (FR-04).
///
/// Stateless: hanya membuat link petunjuk arah lalu meneruskannya ke
/// `url_launcher`. Pembuka link bisa diganti versi palsu saat testing.
/// (Berbagi lokasi ke media sosial termasuk Out of Scope PRD v2.)
class MapsService {
  const MapsService({UrlOpener? openUrl})
    : _openUrl = openUrl ?? _launchExternal;

  final UrlOpener _openUrl;

  /// Link petunjuk arah: Google Maps menghitung rute dari posisi pengguna.
  static Uri directionsUri(double latitude, double longitude) => Uri.https(
    'www.google.com',
    '/maps/dir/',
    {'api': '1', 'destination': '$latitude,$longitude'},
  );

  /// Membuka petunjuk arah di aplikasi Google Maps (atau browser).
  /// false jika lokasi belum punya koordinat atau tidak ada aplikasi
  /// yang bisa membukanya.
  Future<bool> openDirections(Location location) async {
    if (!location.hasCoordinate) return false;
    return _openUrl(directionsUri(location.latitude!, location.longitude!));
  }

  static Future<bool> _launchExternal(Uri uri) =>
      // Buka di aplikasi Google Maps (bukan di dalam aplikasi LapakPindah)
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
