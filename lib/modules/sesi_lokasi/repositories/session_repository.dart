import 'package:flutter/foundation.dart' show protected;
import 'package:lapakpindah/core/database/db_helper.dart';
import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/remote_session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_session_cache.dart';

class SessionException implements Exception {
  final String message;
  const SessionException(this.message);

  @override
  String toString() => message;
}

class SessionRepository {
  SessionRepository({List<SalesSession> initialSessions = const []})
    : _sessions = List.of(initialSessions);

  factory SessionRepository.auto({
    List<SalesSession> initialSessions = const [],
    ApiClient? api,
    DbHelper? dbHelper,
  }) {
    final client = api ?? ApiClient.shared;
    if (client != null) {
      return RemoteSessionRepository(
        client,
        cache: SqliteSessionCache(dbHelper: dbHelper),
      );
    }
    return SessionRepository(initialSessions: initialSessions);
  }

  bool get isRemote => false;

  final List<SalesSession> _sessions;

  Future<List<SalesSession>> fetchAll() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return newestFirst();
  }

  SalesSession? get activeSession {
    for (final session in _sessions) {
      if (session.isActive) return session;
    }
    return null;
  }

  Future<SalesSession?> fetchActive() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return activeSession;
  }

  List<SalesSession> get closedSessions =>
      List.unmodifiable(_sessions.where((s) => !s.isActive));

  Future<SalesSession> open({
    required String locationId,
    required DateTime plannedCloseTime,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));

    if (activeSession != null) {
      throw const SessionException(
        'Masih ada lapak yang buka. Tutup sesi itu dulu.',
      );
    }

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

  Future<SalesSession> close(
    String id,
    DateTime closeTime, {
    DateTime? openTime,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final session = _find(id);
    if (!session.isActive) {
      throw const SessionException('Sesi ini sudah ditutup.');
    }
    if (openTime != null) _checkOpenTime(openTime);
    final start = openTime ?? session.openTime;
    _checkOrder(start, closeTime);
    return _replace(session.copyWith(openTime: start, closeTime: closeTime));
  }

  Future<SalesSession> correctTimes(
    String id, {
    required DateTime openTime,
    DateTime? closeTime,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final session = _find(id);

    _checkOpenTime(openTime);

    if (!session.isActive && closeTime == null) {
      throw const SessionException('Jam tutup wajib diisi.');
    }
    if (closeTime != null) _checkOrder(openTime, closeTime);

    return _replace(session.copyWith(openTime: openTime, closeTime: closeTime));
  }

  @protected
  List<SalesSession> newestFirst() {
    final sorted = List.of(_sessions)
      ..sort((a, b) => b.openTime.compareTo(a.openTime));
    return List.unmodifiable(sorted);
  }

  @protected
  void replaceInMemory(List<SalesSession> sessions) {
    _sessions
      ..clear()
      ..addAll(sessions);
  }

  @protected
  SalesSession upsertInMemory(SalesSession session) {
    final index = _sessions.indexWhere((s) => s.id == session.id);
    if (index == -1) {
      _sessions.add(session);
    } else {
      _sessions[index] = session;
    }
    return session;
  }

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

  static void _checkOpenTime(DateTime openTime) {
    if (openTime.isAfter(DateTime.now())) {
      throw const SessionException(
        'Jam buka tidak boleh melewati jam sekarang.',
      );
    }
  }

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
