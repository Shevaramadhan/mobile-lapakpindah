import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';

abstract class SessionReminderService {

  Future<void> scheduleCloseReminder(SalesSession session, String locationName);

  Future<void> cancelCloseReminder(String sessionId);
}

class DefaultSessionReminderService implements SessionReminderService {
  DefaultSessionReminderService({NotificationService? notifications})
    : _injected = notifications;

  final NotificationService? _injected;

  NotificationService get _notifications => _injected ?? NotificationService();

  @override
  Future<void> scheduleCloseReminder(
    SalesSession session,
    String locationName,
  ) async {

    await _notifications.scheduleSessionCloseReminder(
      sessionId: session.id,
      locationName: locationName,
      plannedCloseAt: session.plannedCloseTime,
    );
  }

  @override
  Future<void> cancelCloseReminder(String sessionId) =>
      _notifications.cancelSessionCloseReminder(sessionId);
}
