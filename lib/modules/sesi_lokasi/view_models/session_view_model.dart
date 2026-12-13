import 'package:flutter/foundation.dart';
import 'package:lapakpindah/core/utils/app_logger.dart';
import 'package:lapakpindah/core/utils/view_status.dart';
import 'package:lapakpindah/modules/pengeluaran/repositories/pengeluaran_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/session_reminder_service.dart';

class SessionViewModel extends ChangeNotifier {

  SessionViewModel({
    SessionRepository? repository,
    PengeluaranRepository? expenseRepository,
    SessionReminderService? reminderService,
  }) : _repository = repository ?? SessionRepository(),
       _expenseRepository = expenseRepository ?? PengeluaranRepository(),
       _reminders = reminderService ?? DefaultSessionReminderService();
  final SessionRepository _repository;
  final PengeluaranRepository _expenseRepository;
  final SessionReminderService _reminders;

  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  List<SalesSession> _sessions = [];

  bool _isSaving = false;
  String? _saveError;

  ViewStatus get status => _status;
  String get errorMessage => _errorMessage;
  List<SalesSession> get sessions => _sessions;
  bool get isSaving => _isSaving;
  String? get saveError => _saveError;

  SalesSession? get activeSession {
    for (final session in _sessions) {
      if (session.isActive) return session;
    }
    return null;
  }

  List<SalesSession> sessionsAt(String locationId) =>
      _sessions.where((s) => s.locationId == locationId).toList();

  SalesSession? lastSessionAt(String locationId) {
    final list = sessionsAt(locationId);
    return list.isEmpty ? null : list.first;
  }

  bool isOpenAt(String locationId) => activeSession?.locationId == locationId;

  Future<bool> hasSessionsAt(String locationId) async {
    final sessions = await _repository.fetchAll();
    return sessions.any((session) => session.locationId == locationId);
  }

  Future<void> loadSessions() async {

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

  static const needsCoordinateMessage =
      'Tandai koordinat lokasi dulu sebelum membuka lapak.';

  Future<SalesSession?> openSession(
    Location location,
    DateTime plannedCloseTime,
  ) async {
    final opened = await _save(() async {

      if (!location.hasCoordinate) {
        throw const SessionException(needsCoordinateMessage);
      }
      final session = await _repository.open(
        locationId: location.id,
        plannedCloseTime: plannedCloseTime,
      );

      if (!_repository.isRemote) {
        await _expenseRepository.applyLocationFixedCostsToSession(
          sessionId: session.id,
          locationId: location.id,
        );
      }
      return session;
    });

    if (opened != null) {
      await _runReminder(
        'menjadwalkan',
        () => _reminders.scheduleCloseReminder(opened, location.name),
      );
    }
    return opened;
  }

  Future<SalesSession?> closeSession(
    SalesSession session, {
    required DateTime openTime,
    required DateTime closeTime,
  }) async {

    final closed = await _save(
      () => _repository.close(
        session.id,
        closeTime,
        openTime: openTime == session.openTime ? null : openTime,
      ),
    );

    if (closed != null) {
      await _runReminder(
        'membatalkan',
        () => _reminders.cancelCloseReminder(closed.id),
      );
    }
    return closed;
  }

  Future<void> _runReminder(
    String action,
    Future<void> Function() reminder,
  ) async {
    try {
      await reminder();
    } catch (e, stackTrace) {
      AppLogger.error(
        'Gagal $action pengingat tutup lapak',
        tag: 'sesi',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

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

  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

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
