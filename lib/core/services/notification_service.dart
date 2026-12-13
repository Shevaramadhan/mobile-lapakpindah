import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'notification_inbox_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const int weeklyEvaluationNotificationId = 4020;

  static int sessionCloseNotificationId(String sessionId) =>
      100000 + (sessionId.hashCode.abs() % 100000);

  static int breakEvenNotificationId(String sessionId) =>
      300000 + (sessionId.hashCode.abs() % 100000);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  static bool _timeZonesInitialized = false;

  static void ensureTimeZonesInitialized() {
    if (_timeZonesInitialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
    _timeZonesInitialized = true;
  }

  static tz.TZDateTime nextWeeklySchedule({
    required DateTime now,
    int weekday = DateTime.sunday,
    int hour = 21,
    int minute = 0,
    tz.Location? location,
  }) {
    ensureTimeZonesInitialized();
    final loc = location ?? tz.local;
    final current = tz.TZDateTime(
      loc,
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
    );
    var scheduled = tz.TZDateTime(
      loc,
      current.year,
      current.month,
      current.day,
      hour,
      minute,
    );
    final daysUntilTarget = (weekday - scheduled.weekday + 7) % 7;
    scheduled = scheduled.add(Duration(days: daysUntilTarget));
    if (!scheduled.isAfter(current)) {
      scheduled = scheduled.add(const Duration(days: 7));
    }
    return scheduled;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    ensureTimeZonesInitialized();
    if (kIsWeb) {
      _initialized = true;
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  Future<void> showExpenseLimitWarning({
    required String sessionId,
    required String locationName,
    required double total,
    required double limit,
  }) async {
    const title = 'Batas pengeluaran tercapai!';
    final body =
        'Total pengeluaran di $locationName sudah mencapai Rp ${_formatRupiah(total)} dari batas Rp ${_formatRupiah(limit)}.';
    await notificationInboxService.addNotification(
      id: 'expense_limit_$sessionId',
      title: title,
      body: body,
      type: 'batas_pengeluaran',
      payload: {'type': 'batas_pengeluaran', 'sessionId': sessionId},
    );

    if (kIsWeb) return;
    if (!_initialized) await initialize();

    final notificationId = sessionId.hashCode.abs();

    const androidDetails = AndroidNotificationDetails(
      'expense_limit_channel',
      'Peringatan Batas Pengeluaran',
      channelDescription:
          'Notifikasi saat pengeluaran mencapai batas anggaran sesi',
      importance: Importance.high,
      priority: Priority.high,
      ticker: 'Peringatan Batas Pengeluaran',
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _plugin.show(
      notificationId,
      'Batas pengeluaran tercapai! 🚨',
      body,
      notificationDetails,
    );
  }

  static const NotificationDetails _sessionCloseDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'session_close_channel',
      'Pengingat Tutup Lapak',
      channelDescription:
          'Pengingat otomatis ketika rencana jam tutup sesi jualan tiba',
      importance: Importance.high,
      priority: Priority.high,
      ticker: 'Waktunya tutup lapak!',
    ),
  );

  static tz.TZDateTime? resolveSessionCloseSchedule({
    required DateTime plannedCloseAt,
    DateTime? now,
    tz.Location? location,
  }) {
    ensureTimeZonesInitialized();
    final loc = location ?? tz.local;
    final current = tz.TZDateTime.from(now ?? DateTime.now(), loc);
    final target = tz.TZDateTime.from(plannedCloseAt, loc);
    if (!target.isAfter(current)) return null;
    return target;
  }

  Future<tz.TZDateTime?> scheduleSessionCloseReminder({
    required String sessionId,
    required String locationName,
    required DateTime plannedCloseAt,
    DateTime? now,
  }) async {
    final scheduledDate = resolveSessionCloseSchedule(
      plannedCloseAt: plannedCloseAt,
      now: now,
    );
    if (scheduledDate == null || kIsWeb) return scheduledDate;
    if (!_initialized) await initialize();

    await _plugin.zonedSchedule(
      sessionCloseNotificationId(sessionId),
      'Waktunya tutup lapak!',
      'Jangan lupa akhiri sesi jualanmu di $locationName.',
      scheduledDate,
      _sessionCloseDetails,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'tutup_lapak:$sessionId',
    );
    return scheduledDate;
  }

  Future<void> cancelSessionCloseReminder(String sessionId) async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    await _plugin.cancel(sessionCloseNotificationId(sessionId));
  }

  static const NotificationDetails _breakEvenDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'break_even_channel',
      'Notifikasi Balik Modal',
      channelDescription: 'Pemberitahuan saat penjualan sesi aktif pertama kali melampaui pengeluaran',
      importance: Importance.high,
      priority: Priority.high,
      ticker: 'Lapak sudah balik modal!',
    ),
  );

  Future<void> showBreakEvenAchieved({
    required String sessionId,
    required String locationName,
    required int totalSales,
    required int totalExpense,
  }) async {
    const title = 'Selamat! Lapakmu hari ini sudah balik modal!';
    final body =
        'Penjualan di $locationName (Rp ${_formatRupiah(totalSales.toDouble())}) sudah melampaui pengeluaran (Rp ${_formatRupiah(totalExpense.toDouble())}).';
    await notificationInboxService.addNotification(
      id: 'break_even_$sessionId',
      title: title,
      body: body,
      type: 'balik_modal',
      payload: {'type': 'balik_modal', 'sessionId': sessionId},
    );

    if (kIsWeb) return;
    if (!_initialized) await initialize();

    await _plugin.show(
      breakEvenNotificationId(sessionId),
      title,
      body,
      _breakEvenDetails,
      payload: 'balik_modal:$sessionId',
    );
  }

  static const NotificationDetails _weeklyEvaluationDetails =
      NotificationDetails(
        android: AndroidNotificationDetails(
          'weekly_evaluation_channel',
          'Pengingat Evaluasi Mingguan',
          channelDescription: 'Pengingat rutin setiap minggu untuk meninjau peringkat laba lokasi jualan',
          importance: Importance.high,
          priority: Priority.high,
          ticker: 'Waktunya Evaluasi Lokasi Minggu Ini',
        ),
      );

  Future<tz.TZDateTime> scheduleWeeklyEvaluationReminder({
    int weekday = DateTime.sunday,
    int hour = 21,
    int minute = 0,
    DateTime? now,
  }) async {
    ensureTimeZonesInitialized();
    final scheduledDate = nextWeeklySchedule(
      now: now ?? DateTime.now(),
      weekday: weekday,
      hour: hour,
      minute: minute,
    );
    if (kIsWeb) return scheduledDate;
    if (!_initialized) await initialize();

    await _plugin.zonedSchedule(
      weeklyEvaluationNotificationId,
      'Waktunya Evaluasi Lokasi Minggu Ini',
      'Cek peringkat lokasi paling menguntungkan dan progres target laba lapak kamu di LapakPindah.',
      scheduledDate,
      _weeklyEvaluationDetails,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,

      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: 'evaluasi_lokasi',
    );
    return scheduledDate;
  }

  Future<void> cancelWeeklyEvaluationReminder() async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    await _plugin.cancel(weeklyEvaluationNotificationId);
  }

  Future<void> showWeeklyEvaluationPreview() async {
    const title = 'Waktunya Evaluasi Lokasi Minggu Ini';
    const body =
        'Cek peringkat lokasi paling menguntungkan dan progres target laba lapak kamu di LapakPindah.';
    await notificationInboxService.addNotification(
      title: title,
      body: body,
      type: 'evaluasi',
      payload: const {'type': 'evaluasi'},
    );

    if (kIsWeb) return;
    if (!_initialized) await initialize();
    await _plugin.show(
      weeklyEvaluationNotificationId,
      title,
      body,
      _weeklyEvaluationDetails,
      payload: 'evaluasi_lokasi',
    );
  }

  void _onNotificationTap(NotificationResponse response) {

  }

  String _formatRupiah(double amount) {
    final intAmount = amount.toInt();
    final str = intAmount.toString();
    final buffer = StringBuffer();
    int counter = 0;

    for (int i = str.length - 1; i >= 0; i--) {
      if (counter == 3) {
        buffer.write('.');
        counter = 0;
      }
      buffer.write(str[i]);
      counter++;
    }

    return buffer.toString().split('').reversed.join();
  }
}
