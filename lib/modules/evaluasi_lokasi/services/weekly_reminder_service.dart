import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/notification_service.dart';

abstract class WeeklyReminderService {
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
  Future<void> sendPreview();
}

class DefaultWeeklyReminderService implements WeeklyReminderService {
  DefaultWeeklyReminderService({NotificationService? notificationService})
    : _notifications = notificationService ?? NotificationService();

  static const String prefKeyEnabled = 'weekly_evaluation_reminder_enabled';

  final NotificationService _notifications;

  @override
  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefKeyEnabled) ?? false;
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    if (enabled) {
      await _notifications.scheduleWeeklyEvaluationReminder();
    } else {
      await _notifications.cancelWeeklyEvaluationReminder();
    }
    await prefs.setBool(prefKeyEnabled, enabled);
  }

  @override
  Future<void> sendPreview() => _notifications.showWeeklyEvaluationPreview();
}
