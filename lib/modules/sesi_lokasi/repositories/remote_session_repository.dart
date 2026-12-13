import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_session_cache.dart';

/// [SessionRepository] versi server: REST API + cache SQLite (FR-03).
///
/// Endpoint sesuai `docs/api/kontrak-api.md` (repo backend), bagian Modul 1:
/// - `GET /sessions`             → riwayat sesi, terbaru dulu
/// - `GET /sessions/active`      → sesi yang sedang buka, atau `null`
/// - `POST /sessions`            → buka lapak (biaya tetap dicatat server, FR-08)
/// - `POST /sessions/:id/close`  → tutup lapak (jam buka boleh ikut dikoreksi)
/// - `PUT /sessions/:id`         → koreksi jam dari Riwayat Sesi
///
/// Aturan sesi (satu sesi aktif, urutan jam, koordinat lokasi) dicek server.
/// Semua [ApiException] diubah menjadi [SessionException], jadi ViewModel
/// tidak perlu tahu data datang dari server atau memori.
class RemoteSessionRepository extends SessionRepository {
  RemoteSessionRepository(this._api, {this.cache});

  final ApiClient _api;
  final SqliteSessionCache? cache;

  @override
  bool get isRemote => true;

  // ── Read ──

  @override
  Future<List<SalesSession>> fetchAll() async {
    try {
      final json = await _api.get('sessions') as List<dynamic>;
      final items = json.cast<Map<String, dynamic>>();
      final sessions = items.map(SalesSession.fromJson).toList();
      replaceInMemory(sessions);
      await cache?.saveAll(sessions, locationNames: _locationNames(items));
      return newestFirst();
    } on ApiException catch (e) {
      // Internet putus di lapangan → pakai salinan terakhir di SQLite
      if (e.isNetworkError && await _loadFromCache()) return newestFirst();
      throw SessionException(e.message);
    }
  }

  /// Sesi aktif dari server. Jika berbeda dari salinan di memori (misalnya
  /// sesi ditutup dari perangkat lain), seluruh daftar dimuat ulang.
  @override
  Future<SalesSession?> fetchActive() async {
    try {
      final json = await _api.get('sessions/active');
      final session = json == null
          ? null
          : SalesSession.fromJson(json as Map<String, dynamic>);
      if (activeSession?.id != session?.id) {
        await _refreshQuietly();
      } else if (session != null) {
        upsertInMemory(session);
      }
      return session;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        await _loadFromCache();
        return activeSession;
      }
      throw SessionException(e.message);
    }
  }

  // ── Buka lapak ──

  @override
  Future<SalesSession> open({
    required String locationId,
    required DateTime plannedCloseTime,
  }) async {
    final id = int.tryParse(locationId);
    if (id == null) throw const SessionException('Lokasi tidak ditemukan.');
    final json = await _send(
      () => _api.post(
        'sessions',
        body: {'locationId': id, 'plannedCloseAt': _iso(plannedCloseTime)},
      ),
    );
    return _remember(json);
  }

  // ── Tutup lapak ──

  @override
  Future<SalesSession> close(
    String id,
    DateTime closeTime, {
    DateTime? openTime,
  }) async {
    final json = await _send(
      () => _api.post(
        'sessions/$id/close',
        body: {
          if (openTime != null) 'openedAt': _iso(openTime),
          'closedAt': _iso(closeTime),
        },
      ),
    );
    return _remember(json);
  }

  // ── Koreksi jam manual ──

  @override
  Future<SalesSession> correctTimes(
    String id, {
    required DateTime openTime,
    DateTime? closeTime,
  }) async {
    final json = await _send(
      () => _api.put(
        'sessions/$id',
        body: {
          'openedAt': _iso(openTime),
          if (closeTime != null) 'closedAt': _iso(closeTime),
        },
      ),
    );
    return _remember(json);
  }

  // ── Bagian dalam ──

  /// Jam dikirim sebagai teks ISO UTC, sesuai kontrak API.
  static String _iso(DateTime time) => time.toUtc().toIso8601String();

  static Map<String, String> _locationNames(List<Map<String, dynamic>> items) =>
      {
        for (final item in items)
          if (item['locationName'] is String)
            item['locationId'].toString(): item['locationName'] as String,
      };

  /// Mengisi memori dari SQLite. false jika cache kosong.
  Future<bool> _loadFromCache() async {
    final cached = await cache?.readAll() ?? const <SalesSession>[];
    if (cached.isEmpty) return false;
    replaceInMemory(cached);
    return true;
  }

  /// Muat ulang daftar tanpa menggagalkan pemanggil (dipakai fetchActive).
  Future<void> _refreshQuietly() async {
    try {
      await fetchAll();
    } on SessionException {
      // Daftar lama tetap dipakai; layar akan memuat ulang nanti.
    }
  }

  /// Menjalankan request simpan; error server diubah ke pesan yang ramah.
  Future<dynamic> _send(Future<dynamic> Function() request) async {
    try {
      return await request();
    } on ApiException catch (e) {
      // 422: tampilkan pesan kolom pertama, misal "Jam tutup wajib diisi"
      final message = e.fieldErrors.isNotEmpty
          ? e.fieldErrors.values.first
          : e.message;
      throw SessionException(message);
    }
  }

  /// Sesi hasil simpan dari server → disimpan juga di memori & SQLite.
  Future<SalesSession> _remember(dynamic json) async {
    final map = json as Map<String, dynamic>;
    final saved = SalesSession.fromJson(map);
    // Sesi aktif lama di memori pasti sudah usang jika server membuka sesi baru.
    if (saved.isActive) {
      final stale = activeSession;
      if (stale != null && stale.id != saved.id) await _refreshQuietly();
    }
    upsertInMemory(saved);
    await cache?.save(saved, locationName: map['locationName'] as String?);
    return saved;
  }
}
