import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lapakpindah/core/services/notification_inbox_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/core/widgets/notification_bell_button.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NotificationInboxService', () {
    test(
      'menambah notifikasi, menghitung unread, dan menyimpan ke storage',
      () async {
        final service = NotificationInboxService();
        expect(service.unreadCount, 0);

        await service.addNotification(
          id: 'notif-1',
          title: 'Batas pengeluaran tercapai!',
          body: 'Pengeluaran di CFD Jam Gadang mencapai batas.',
          type: 'batas_pengeluaran',
        );
        await service.addNotification(
          id: 'notif-2',
          title: 'Selamat! Lapakmu balik modal!',
          body: 'Penjualan melampaui pengeluaran hari ini.',
          type: 'balik_modal',
        );

        expect(service.items.length, 2);
        expect(service.items.first.id, 'notif-2');
        expect(service.unreadCount, 2);

        // Duplikasi ID tidak menambah item baru.
        await service.addNotification(
          id: 'notif-1',
          title: 'Duplikat',
          body: 'Tidak boleh ganda',
        );
        expect(service.items.length, 2);

        // Muat ulang dari SharedPreferences pada instance baru.
        final reloaded = NotificationInboxService();
        await reloaded.load();
        expect(reloaded.items.length, 2);
        expect(reloaded.unreadCount, 2);
      },
    );

    test('markAsRead, markAllAsRead, dan clearAll bekerja benar', () async {
      final service = NotificationInboxService();
      await service.addNotification(
        id: 'a',
        title: 'Evaluasi Mingguan',
        body: 'Cek peringkat lokasi minggu ini.',
        type: 'evaluasi',
      );
      await service.addNotification(
        id: 'b',
        title: 'Waktunya tutup lapak!',
        body: 'Akhiri sesi jualanmu.',
        type: 'tutup_lapak',
      );

      await service.markAsRead('a');
      expect(service.unreadCount, 1);

      await service.markAllAsRead();
      expect(service.unreadCount, 0);
      expect(service.hasUnread, isFalse);

      await service.clearAll();
      expect(service.items, isEmpty);
    });
  });

  group('NotificationBellButton', () {
    testWidgets(
      'menyembunyikan badge saat 0, menampilkan angka merah saat ada notif, dan 9+ bila > 9',
      (tester) async {
        final service = NotificationInboxService();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              appBar: AppBar(
                title: const Text('LapakPindah'),
                actions: [NotificationBellButton(inboxService: service)],
              ),
            ),
          ),
        );

        expect(
          find.byKey(const Key('notification_bell_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('notification_unread_badge')),
          findsNothing,
        );

        await service.addNotification(
          title: 'Waktunya Evaluasi Lokasi',
          body: 'Cek peringkat lokasi paling menguntungkan.',
          type: 'evaluasi',
        );
        await tester.pump();

        expect(
          find.byKey(const Key('notification_unread_badge')),
          findsOneWidget,
        );
        expect(find.text('1'), findsOneWidget);

        for (var i = 0; i < 10; i++) {
          await service.addNotification(
            title: 'Notif $i',
            body: 'Isi notifikasi $i',
          );
        }
        await tester.pump();

        expect(find.text('9+'), findsOneWidget);
      },
    );

    testWidgets(
      'menekan lonceng membuka panel daftar notifikasi dan menekan item menandai terbaca',
      (tester) async {
        final service = NotificationInboxService();
        InAppNotification? tappedItem;

        await service.addNotification(
          id: 'eval-1',
          title: 'Waktunya Evaluasi Lokasi',
          body: 'Lihat peringkat lokasi terbaik minggu ini.',
          type: 'evaluasi',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              appBar: AppBar(
                title: const Text('LapakPindah'),
                actions: [
                  NotificationBellButton(
                    inboxService: service,
                    onItemTap: (item) => tappedItem = item,
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('notification_bell_button')));
        await tester.pumpAndSettle();

        expect(find.text('Notifikasi'), findsOneWidget);
        expect(find.text('1 baru'), findsOneWidget);
        expect(find.text('Waktunya Evaluasi Lokasi'), findsOneWidget);

        await tester.tap(find.text('Waktunya Evaluasi Lokasi'));
        await tester.pumpAndSettle();

        expect(tappedItem?.id, 'eval-1');
        expect(service.unreadCount, 0);
        expect(
          find.byKey(const Key('notification_unread_badge')),
          findsNothing,
        );
      },
    );
  });
}
