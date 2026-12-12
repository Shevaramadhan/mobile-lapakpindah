import 'package:flutter_test/flutter_test.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/services/session_reminder_service.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:timezone/timezone.dart' as tz;

const _cfd = Location(
  id: 'loc-cfd',
  name: 'CFD Jam Gadang',
  latitude: -0.3051,
  longitude: 100.3694,
);

/// Pengingat palsu: mencatat panggilan, bisa dibuat gagal.
class _FakeReminders implements SessionReminderService {
  final scheduled = <(SalesSession, String)>[];
  final cancelled = <String>[];
  bool fail = false;

  @override
  Future<void> scheduleCloseReminder(
    SalesSession session,
    String locationName,
  ) async {
    if (fail) throw Exception('izin notifikasi ditolak');
    scheduled.add((session, locationName));
  }

  @override
  Future<void> cancelCloseReminder(String sessionId) async {
    if (fail) throw Exception('izin notifikasi ditolak');
    cancelled.add(sessionId);
  }
}

/// NotificationService palsu: hanya dua method FR-05 yang dipakai.
class _FakeNotifications implements NotificationService {
  final calls = <String>[];

  @override
  Future<tz.TZDateTime?> scheduleSessionCloseReminder({
    required String sessionId,
    required String locationName,
    required DateTime plannedCloseAt,
    DateTime? now,
  }) async {
    calls.add('jadwal $sessionId $locationName ${plannedCloseAt.hour}');
    return null;
  }

  @override
  Future<void> cancelSessionCloseReminder(String sessionId) async {
    calls.add('batal $sessionId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeReminders reminders;
  late SessionViewModel vm;

  setUp(() {
    reminders = _FakeReminders();
    vm = SessionViewModel(
      repository: SessionRepository(),
      reminderService: reminders,
    );
  });

  DateTime inTwoHours() => DateTime.now().add(const Duration(hours: 2));

  // ── Buka lapak ──
  test('buka lapak menjadwalkan pengingat pada rencana jam tutup', () async {
    final planned = inTwoHours();
    final session = await vm.openSession(_cfd, planned);

    expect(session, isNotNull);
    expect(reminders.scheduled, hasLength(1));
    final (scheduledSession, locationName) = reminders.scheduled.single;
    expect(scheduledSession.id, session!.id);
    expect(scheduledSession.plannedCloseTime, planned);
    expect(locationName, 'CFD Jam Gadang');
  });

  test('buka lapak yang ditolak tidak menjadwalkan pengingat', () async {
    const noCoordinate = Location(id: 'loc-b', name: 'Area Perkantoran');
    final session = await vm.openSession(noCoordinate, inTwoHours());

    expect(session, isNull);
    expect(reminders.scheduled, isEmpty);
  });

  test('pengingat gagal tidak menggagalkan buka lapak', () async {
    reminders.fail = true;
    final session = await vm.openSession(_cfd, inTwoHours());

    expect(session, isNotNull);
    expect(vm.saveError, isNull);
    expect(vm.activeSession?.id, session!.id);
  });

  // ── Tutup lapak ──
  test('tutup lapak membatalkan pengingat sesi itu', () async {
    final session = (await vm.openSession(_cfd, inTwoHours()))!;
    final closed = await vm.closeSession(
      session,
      openTime: session.openTime,
      closeTime: DateTime.now(),
    );

    expect(closed, isNotNull);
    expect(reminders.cancelled, [session.id]);
  });

  test('tutup lapak yang gagal tidak membatalkan pengingat', () async {
    final session = (await vm.openSession(_cfd, inTwoHours()))!;
    // Jam tutup sebelum jam buka → ditolak repository.
    final closed = await vm.closeSession(
      session,
      openTime: session.openTime,
      closeTime: session.openTime.subtract(const Duration(hours: 1)),
    );

    expect(closed, isNull);
    expect(vm.saveError, isNotNull);
    expect(reminders.cancelled, isEmpty);
  });

  test('pengingat gagal dibatalkan tidak menggagalkan tutup lapak', () async {
    final session = (await vm.openSession(_cfd, inTwoHours()))!;
    reminders.fail = true;
    final closed = await vm.closeSession(
      session,
      openTime: session.openTime,
      closeTime: DateTime.now(),
    );

    expect(closed, isNotNull);
    expect(vm.saveError, isNull);
    expect(vm.activeSession, isNull);
  });

  // ── Service asli meneruskan ke NotificationService milik core ──
  test('DefaultSessionReminderService meneruskan data sesi', () async {
    final notifications = _FakeNotifications();
    final service = DefaultSessionReminderService(notifications: notifications);
    final session = SalesSession(
      id: 'sesi-1',
      locationId: 'loc-cfd',
      openTime: DateTime(2026, 12, 12, 16),
      plannedCloseTime: DateTime(2026, 12, 12, 21),
    );

    await service.scheduleCloseReminder(session, 'CFD Jam Gadang');
    await service.cancelCloseReminder('sesi-1');

    expect(notifications.calls, [
      'jadwal sesi-1 CFD Jam Gadang 21',
      'batal sesi-1',
    ]);
  });
}
