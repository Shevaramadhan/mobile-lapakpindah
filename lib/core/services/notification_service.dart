import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Service notifikasi lokal untuk seluruh aplikasi.
///
/// Menangani notifikasi lokal (FR-05, FR-10, FR-15, FR-20 di PRD):
/// - FR-10 (Modul 2): peringatan batas pengeluaran sekali per sesi.
/// - FR-20 (Modul 4): pengingat mingguan meninjau evaluasi lokasi (Minggu 21:00 WIB).
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// ID tetap untuk notifikasi mingguan FR-20 agar tidak menumpuk duplikat.
  static const int weeklyEvaluationNotificationId = 4020;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  static bool _timeZonesInitialized = false;

  /// Menginisialisasi database zona waktu (default WIB / Asia/Jakarta).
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

  /// Menghitung jadwal mingguan berikutnya (default: Minggu pukul 21:00).
  ///
  /// Fungsi murni ini dipisah agar mudah diuji dengan unit test.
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

  /// Inisialisasi plugin notifikasi (panggil di main()).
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

    // Minta izin notifikasi untuk Android 13+ (API 33+)
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  /// Menampilkan notifikasi peringatan batas pengeluaran (FR-10).
  ///
  /// [sessionId] dipakai sebagai ID notifikasi supaya tidak muncul duplikat
  /// (hanya 1x per sesi).
  Future<void> showExpenseLimitWarning({
    required String sessionId,
    required String locationName,
    required double total,
    required double limit,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();

    // Gunakan hash sessionId sebagai notification ID agar unik per sesi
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
      'Total pengeluaran di $locationName sudah mencapai Rp ${_formatRupiah(total)} dari batas Rp ${_formatRupiah(limit)}.',
      notificationDetails,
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

  /// Menjadwalkan notifikasi lokal mingguan (FR-20: default Minggu pukul 21:00 WIB).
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
      // Memakai inexactAllowWhileIdle agar berjalan mulus di Android 14/15 tanpa izin alarm khusus.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: 'evaluasi_lokasi',
    );
    return scheduledDate;
  }

  /// Membatalkan jadwal notifikasi mingguan (FR-20).
  Future<void> cancelWeeklyEvaluationReminder() async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    await _plugin.cancel(weeklyEvaluationNotificationId);
  }

  /// Menampilkan contoh notifikasi evaluasi sekarang (untuk uji langsung di perangkat).
  Future<void> showWeeklyEvaluationPreview() async {
    if (kIsWeb) return;
    if (!_initialized) await initialize();
    await _plugin.show(
      weeklyEvaluationNotificationId,
      'Waktunya Evaluasi Lokasi Minggu Ini',
      'Cek peringkat lokasi paling menguntungkan dan progres target laba lapak kamu di LapakPindah.',
      _weeklyEvaluationDetails,
      payload: 'evaluasi_lokasi',
    );
  }

  /// Callback saat notifikasi di-tap (bisa dipakai untuk navigasi ke layar tertentu).
  void _onNotificationTap(NotificationResponse response) {
    // TODO: bisa tambahkan navigasi ke layar terkait saat notifikasi ditap
  }

  /// Format angka ke Rupiah sederhana (mis. 200000 → "200.000").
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
