import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan status apakah pengguna sudah pernah melihat panduan awal (Onboarding).
///
/// Panduan hanya tampil otomatis pada pembukaan aplikasi pertama kali agar
/// pedagang tetap bisa langsung membuka lapak pada pemakaian harian.
class OnboardingPrefs {
  OnboardingPrefs._();

  static const String seenKey = 'lapakpindah_onboarding_seen_v1';

  /// Mengembalikan `true` jika pengguna sudah pernah menyelesaikan atau melewati Onboarding.
  static Future<bool> hasSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(seenKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Menandai panduan awal telah dilihat sehingga tidak muncul ulang otomatis.
  static Future<void> markSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(seenKey, true);
    } catch (_) {
      // Abaikan bila penyimpanan lokal tidak tersedia di lingkungan pengujian tertentu.
    }
  }

  /// Menghapus status panduan (berguna untuk pengujian unit/widget).
  static Future<void> reset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(seenKey);
    } catch (_) {
      // Abaikan di lingkungan tanpa penyimpanan lokal.
    }
  }
}
