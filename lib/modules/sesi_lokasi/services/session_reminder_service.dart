import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';

/// Kontrak pengingat jam tutup lapak (FR-05).
///
/// Dipisah dari ViewModel agar bisa diganti versi palsu saat test,
/// sama seperti pengingat mingguan di Modul 4.
abstract class SessionReminderService {
  /// Menjadwalkan notifikasi pada rencana jam tutup sesi.
  Future<void> scheduleCloseReminder(SalesSession session, String locationName);

  /// Membatalkan notifikasi sesi yang sudah ditutup.
  Future<void> cancelCloseReminder(String sessionId);
}

/// Implementasi asli: meneruskan ke [NotificationService] milik core.
class DefaultSessionReminderService implements SessionReminderService {
  DefaultSessionReminderService({NotificationService? notifications})
    : _injected = notifications;

  final NotificationService? _injected;

  // Dibuat saat dipakai saja, agar membuat ViewModel tidak ikut
  // menyalakan plugin notifikasi (misalnya di test).
  NotificationService get _notifications => _injected ?? NotificationService();

  @override
  Future<void> scheduleCloseReminder(
    SalesSession session,
    String locationName,
  ) async {
    // Jam tutup yang sudah lewat otomatis dilewati oleh NotificationService.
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
