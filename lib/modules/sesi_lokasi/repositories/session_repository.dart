import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';

/// Error dari proses data sesi (pesan siap ditampilkan ke pengguna).
class SessionException implements Exception {
  final String message;
  const SessionException(this.message);

  @override
  String toString() => message;
}

/// Data layer sesi jualan (M3: lapisan Data pada MVVM).
///
/// Satu objek dipakai BERSAMA oleh semua modul (dibuat di main.dart), supaya
/// Beranda, Pengeluaran, Penjualan, dan Evaluasi membaca sesi yang sama.
/// Penyimpanan sementara di memori selama aplikasi berjalan.
class SessionRepository {
  SessionRepository({List<SalesSession> initialSessions = const []})
    : _sessions = List.of(initialSessions);

  final List<SalesSession> _sessions;

  // ── Read ──

  /// Semua sesi, yang terbaru di atas.
  Future<List<SalesSession>> fetchAll() async {
    await Future.delayed(const Duration(milliseconds: 300));
    final sorted = List.of(_sessions)
      ..sort((a, b) => b.openTime.compareTo(a.openTime));
    return List.unmodifiable(sorted);
  }

  /// Sesi yang sedang berjalan, atau null. Aturan: maksimal satu sesi aktif.
  SalesSession? get activeSession {
    for (final session in _sessions) {
      if (session.isActive) return session;
    }
    return null;
  }

  /// Versi Future dari [activeSession], untuk dipakai ViewModel modul lain.
  Future<SalesSession?> fetchActive() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return activeSession;
  }

  /// Sesi yang sudah ditutup (dipakai Modul 4 untuk menghitung laba).
  List<SalesSession> get closedSessions =>
      List.unmodifiable(_sessions.where((s) => !s.isActive));

  // ── Buka lapak ──

  Future<SalesSession> open({
    required String locationId,
    required DateTime plannedCloseTime,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));

    // Aturan PRD: hanya boleh ada satu sesi aktif dalam satu waktu.
    if (activeSession != null) {
      throw const SessionException(
        'Masih ada lapak yang buka. Tutup sesi itu dulu.',
      );
    }

    // Jam buka diambil otomatis dari jam perangkat.
    final now = DateTime.now();
    if (!plannedCloseTime.isAfter(now)) {
      throw const SessionException('Rencana jam tutup harus setelah jam buka.');
    }

    final session = SalesSession(
      id: 'sesi-${now.microsecondsSinceEpoch}',
      locationId: locationId,
      openTime: now,
      plannedCloseTime: plannedCloseTime,
    );
    _sessions.add(session);
    return session;
  }

  // ── Tutup lapak ──

  Future<SalesSession> close(String id, DateTime closeTime) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final session = _find(id);
    if (!session.isActive) {
      throw const SessionException('Sesi ini sudah ditutup.');
    }
    _checkOrder(session.openTime, closeTime);
    return _replace(session.copyWith(closeTime: closeTime));
  }

  // ── Koreksi jam manual (lupa menekan tombol) ──

  Future<SalesSession> correctTimes(
    String id, {
    required DateTime openTime,
    DateTime? closeTime,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final session = _find(id);

    if (openTime.isAfter(DateTime.now())) {
      throw const SessionException(
        'Jam buka tidak boleh melewati jam sekarang.',
      );
    }
    // Sesi selesai wajib tetap punya jam tutup.
    if (!session.isActive && closeTime == null) {
      throw const SessionException('Jam tutup wajib diisi.');
    }
    if (closeTime != null) _checkOrder(openTime, closeTime);

    return _replace(session.copyWith(openTime: openTime, closeTime: closeTime));
  }

  // ── Bantuan ──

  SalesSession _find(String id) {
    for (final session in _sessions) {
      if (session.id == id) return session;
    }
    throw const SessionException('Sesi tidak ditemukan.');
  }

  SalesSession _replace(SalesSession updated) {
    final index = _sessions.indexWhere((s) => s.id == updated.id);
    _sessions[index] = updated;
    return updated;
  }

  /// Jam tutup harus setelah jam buka, dan tidak boleh di masa depan.
  static void _checkOrder(DateTime openTime, DateTime closeTime) {
    if (!closeTime.isAfter(openTime)) {
      throw const SessionException('Jam tutup harus setelah jam buka.');
    }
    if (closeTime.isAfter(DateTime.now())) {
      throw const SessionException(
        'Jam tutup tidak boleh melewati jam sekarang.',
      );
    }
  }
}
