import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';

/// Membuka sebuah alamat web/aplikasi; true jika berhasil dibuka.
typedef UrlOpener = Future<bool> Function(Uri uri);

/// Membagikan teks lewat lembar "Bagikan" bawaan HP.
typedef TextSharer = Future<void> Function(String text, String subject);

/// Service Google Maps untuk lokasi lapak (FR-04).
///
/// Stateless: hanya membuat link Google Maps lalu meneruskannya ke
/// `url_launcher` (buka rute) atau `share_plus` (bagikan link).
/// Keduanya bisa diganti versi palsu saat testing.
class MapsService {
  const MapsService({UrlOpener? openUrl, TextSharer? shareText})
    : _openUrl = openUrl ?? _launchExternal,
      _shareText = shareText ?? _shareWithSystem;

  final UrlOpener _openUrl;
  final TextSharer _shareText;

  /// Link petunjuk arah: Google Maps menghitung rute dari posisi pengguna.
  static Uri directionsUri(double latitude, double longitude) => Uri.https(
    'www.google.com',
    '/maps/dir/',
    {'api': '1', 'destination': '$latitude,$longitude'},
  );

  /// Link titik lokasi: penerima melihat pin lapak di Google Maps.
  static Uri placeUri(double latitude, double longitude) => Uri.https(
    'www.google.com',
    '/maps/search/',
    {'api': '1', 'query': '$latitude,$longitude'},
  );

  /// Teks yang dibagikan, misal ke WhatsApp.
  static String shareMessage(Location location) {
    return [
      'Lokasi lapak: ${location.name}',
      ?location.note, // catatan hanya ditulis jika ada
      'Buka di Google Maps: '
          '${placeUri(location.latitude!, location.longitude!)}',
    ].join('\n');
  }

  /// Membuka petunjuk arah di aplikasi Google Maps (atau browser).
  /// false jika lokasi belum punya koordinat atau tidak ada aplikasi
  /// yang bisa membukanya.
  Future<bool> openDirections(Location location) async {
    if (!location.hasCoordinate) return false;
    return _openUrl(directionsUri(location.latitude!, location.longitude!));
  }

  /// Membagikan nama lokasi + link Google Maps lewat lembar Bagikan HP.
  Future<void> shareLocation(Location location) {
    if (!location.hasCoordinate) {
      throw StateError('Lokasi belum punya koordinat');
    }
    return _shareText(shareMessage(location), 'Lokasi ${location.name}');
  }

  static Future<bool> _launchExternal(Uri uri) =>
      // Buka di aplikasi Google Maps (bukan di dalam aplikasi LapakPindah)
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static Future<void> _shareWithSystem(String text, String subject) async {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }
}
