import 'package:lapakpindah/core/network/api_client.dart';
import 'package:lapakpindah/core/network/api_exception.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/sqlite_session_cache.dart';

class RemoteSessionRepository extends SessionRepository {
  RemoteSessionRepository(this._api, {this.cache});

  final ApiClient _api;
  final SqliteSessionCache? cache;

  @override
  bool get isRemote => true;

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

      if (e.isNetworkError && await _loadFromCache()) return newestFirst();
      throw SessionException(e.message);
    }
  }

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

  static String _iso(DateTime time) => time.toUtc().toIso8601String();

  static Map<String, String> _locationNames(List<Map<String, dynamic>> items) =>
      {
        for (final item in items)
          if (item['locationName'] is String)
            item['locationId'].toString(): item['locationName'] as String,
      };

  Future<bool> _loadFromCache() async {
    final cached = await cache?.readAll() ?? const <SalesSession>[];
    if (cached.isEmpty) return false;
    replaceInMemory(cached);
    return true;
  }

  Future<void> _refreshQuietly() async {
    try {
      await fetchAll();
    } on SessionException {

    }
  }

  Future<dynamic> _send(Future<dynamic> Function() request) async {
    try {
      return await request();
    } on ApiException catch (e) {

      final message = e.fieldErrors.isNotEmpty
          ? e.fieldErrors.values.first
          : e.message;
      throw SessionException(message);
    }
  }

  Future<SalesSession> _remember(dynamic json) async {
    final map = json as Map<String, dynamic>;
    final saved = SalesSession.fromJson(map);

    if (saved.isActive) {
      final stale = activeSession;
      if (stale != null && stale.id != saved.id) await _refreshQuietly();
    }
    upsertInMemory(saved);
    await cache?.save(saved, locationName: map['locationName'] as String?);
    return saved;
  }
}
