import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';

/// State sesi jualan (FR-03): buka lapak, tutup lapak, koreksi jam, riwayat.
class SessionViewModel extends ChangeNotifier {
  // ── Sumber data ──
  // PengeluaranRepository (Modul 2) dipakai untuk mencatat biaya tetap lokasi
  // secara otomatis saat lapak dibuka (FR-08).
  SessionViewModel({
    SessionRepository? repository,
    PengeluaranRepository? expenseRepository,
  }) : _repository = repository ?? SessionRepository(),
       _expenseRepository = expenseRepository ?? PengeluaranRepository();
  final SessionRepository _repository;
  final PengeluaranRepository _expenseRepository;

  // ── State daftar sesi ──
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<SalesSession> _sessions = []; // terbaru di atas

  // ── State proses simpan (buka / tutup / koreksi) ──
  bool _isSaving = false;
  String? _saveError;

  // ── Getter untuk UI ──
  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<SalesSession> get sessions => _sessions;
  bool get isSaving => _isSaving;
  String? get saveError => _saveError;

  /// Sesi yang sedang berjalan (maksimal satu), atau null.
  SalesSession? get activeSession {
    for (final session in _sessions) {
      if (session.isActive) return session;
    }
    return null;
  }

  // ── Ringkasan per lokasi (untuk kartu & detail lokasi) ──

  List<SalesSession> sessionsAt(String locationId) =>
      _sessions.where((s) => s.locationId == locationId).toList();

  /// Sesi terakhir di lokasi ini, atau null jika belum pernah jualan di sana.
  SalesSession? lastSessionAt(String locationId) {
    final list = sessionsAt(locationId);
    return list.isEmpty ? null : list.first;
  }

  bool isOpenAt(String locationId) => activeSession?.locationId == locationId;

  /// true jika lokasi sudah pernah dipakai berjualan (sesi aktif maupun
  /// selesai). Dibaca langsung dari repository (SSOT) agar tidak bergantung
  /// pada daftar yang sudah dimuat layar. Dipakai sebelum menghapus lokasi.
  Future<bool> hasSessionsAt(String locationId) async {
    final sessions = await _repository.fetchAll();
    return sessions.any((session) => session.locationId == locationId);
  }

  // ── Memuat semua sesi ──

  Future<void> loadSessions() async {
    // Muat ulang diam-diam jika data sudah pernah tampil (tanpa layar loading).
    if (_status != ViewStatus.success) {
      _status = ViewStatus.loading;
      notifyListeners();
    }

    try {
      _sessions = await _repository.fetchAll();
      _status = ViewStatus.success;
    } catch (e) {
      _errorMessage = e.toString();
      _status = ViewStatus.error;
    }
    notifyListeners();
  }

  // ── Buka lapak ──

  /// Pesan saat lokasi belum punya koordinat GPS.
  static const needsCoordinateMessage =
      'Tandai koordinat lokasi dulu sebelum membuka lapak.';

  /// Aturan kelompok: lapak hanya bisa dibuka di lokasi yang sudah punya
  /// koordinat (FR-02), agar Rute ke lokasi (FR-04) selalu bisa dipakai.
  Future<SalesSession?> openSession(
    Location location,
    DateTime plannedCloseTime,
  ) {
    return _save(() async {
      // Pengaman kedua (lembar Buka Lapak juga mengunci tombolnya)
      if (!location.hasCoordinate) {
        throw const SessionException(needsCoordinateMessage);
      }
      final session = await _repository.open(
        locationId: location.id,
        plannedCloseTime: plannedCloseTime,
      );
      // FR-08: biaya tetap lokasi otomatis dicatat sebagai pengeluaran sesi.
      await _expenseRepository.applyLocationFixedCostsToSession(
        sessionId: session.id,
        locationId: location.id,
      );
      return session;
    });
  }

  // ── Tutup lapak ──

  Future<SalesSession?> closeSession(
    SalesSession session, {
    required DateTime openTime,
    required DateTime closeTime,
  }) {
    return _save(() async {
      // Jam buka ikut dikirim karena bisa dikoreksi di lembar Tutup Lapak.
      if (openTime != session.openTime) {
        await _repository.correctTimes(session.id, openTime: openTime);
      }
      return _repository.close(session.id, closeTime);
    });
  }

  // ── Koreksi jam dari Riwayat Sesi ──

  Future<SalesSession?> correctTimes(
    SalesSession session, {
    required DateTime openTime,
    DateTime? closeTime,
  }) {
    return _save(
      () => _repository.correctTimes(
        session.id,
        openTime: openTime,
        closeTime: closeTime,
      ),
    );
  }

  /// Menghapus pesan gagal lama saat lembar dibuka lagi.
  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  /// Alur simpan yang sama untuk buka, tutup, dan koreksi:
  /// loading → jalankan aksi → muat ulang daftar → selesai (berhasil/gagal).
  Future<SalesSession?> _save(Future<SalesSession> Function() action) async {
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      final result = await action();
      _sessions = await _repository.fetchAll();
      _status = ViewStatus.success;
      return result;
    } on SessionException catch (e) {
      _saveError = e.message;
      return null;
    } catch (_) {
      _saveError = 'Sesi gagal disimpan. Coba lagi.';
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
