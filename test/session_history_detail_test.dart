import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/sales_session.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/session_repository.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/location_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/view_models/session_view_model.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/location_detail_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/session_history_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/views/widgets/time_field.dart';

const _pasar = Location(id: 'loc-a', name: 'Pasar Kaget');
const _kantor = Location(id: 'loc-b', name: 'Area Perkantoran');

/// Sesi selesai yang dibuka [daysAgo] hari lalu di [locationId].
SalesSession _closedSession(String id, String locationId, int daysAgo) {
  final open = DateUtils.dateOnly(DateTime.now())
      .subtract(Duration(days: daysAgo))
      .add(const Duration(hours: 7));
  return SalesSession(
    id: id,
    locationId: locationId,
    openTime: open,
    plannedCloseTime: open.add(const Duration(hours: 3)),
    closeTime: open.add(const Duration(hours: 3)),
  );
}

/// Layar Modul 1 lengkap dengan ViewModel lokasi & sesi.
/// Sesi: hari ini & 40 hari lalu di Pasar Kaget, 3 hari lalu di Perkantoran.
Future<void> _pump(WidgetTester tester, Widget screen) async {
  final locationVm = LocationViewModel(
    repository: LocationRepository(initialLocations: const [_pasar, _kantor]),
  );
  final sessionVm = SessionViewModel(
    repository: SessionRepository(
      initialSessions: [
        _closedSession('s-1', 'loc-a', 0),
        _closedSession('s-2', 'loc-b', 3),
        _closedSession('s-3', 'loc-a', 40),
      ],
    ),
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: locationVm),
        ChangeNotifierProvider.value(value: sessionVm),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  // Repository memakai jeda palsu (Future.delayed): jalankan tanpa await,
  // lalu majukan waktu test dengan pump agar jeda selesai.
  locationVm.loadLocations();
  sessionVm.loadSessions();
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// Ketuk pilihan di lembar bawah yang sedang terbuka.
Future<void> _choose(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(BottomSheet), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  // ── Riwayat Sesi: filter lokasi (lembar pilihan) & tanggal (rentang) ──
  testWidgets('filter lokasi lewat lembar pilihan, lalu hapus filter', (
    tester,
  ) async {
    await _pump(tester, const SessionHistoryScreen());
    expect(find.text('3 sesi ditemukan'), findsOneWidget);
    expect(find.text('Hapus filter'), findsNothing);

    await tester.tap(find.text('Semua lokasi'));
    await tester.pumpAndSettle();
    expect(find.text('Tampilkan sesi di'), findsOneWidget);
    await _choose(tester, 'Pasar Kaget');
    expect(find.text('2 sesi ditemukan'), findsOneWidget);

    await tester.tap(find.text('Hapus filter'));
    await tester.pumpAndSettle();
    expect(find.text('3 sesi ditemukan'), findsOneWidget);
    expect(find.text('Semua lokasi'), findsOneWidget);
  });

  testWidgets('filter tanggal membuka kalender rentang berbahasa Indonesia', (
    tester,
  ) async {
    await _pump(tester, const SessionHistoryScreen());

    await tester.tap(find.text('Semua tanggal'));
    await tester.pumpAndSettle();

    // Teks bawaan Flutter sudah diganti bahasa Indonesia
    expect(find.text('Pilih rentang tanggal'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Tanggal mulai'), findsOneWidget);
    expect(find.byTooltip('Tutup'), findsOneWidget);
    // Tanpa ikon pensil (mode ketik tanggal)
    expect(
      find.descendant(
        of: find.byType(DateRangePickerDialog),
        matching: find.byIcon(Icons.edit_outlined),
      ),
      findsNothing,
    );

    // Tutup tanpa memilih → filter tidak berubah
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('3 sesi ditemukan'), findsOneWidget);
  });

  // ── Detail Lokasi: riwayat lokasi ini saja, tanpa "Lihat semua" ──
  testWidgets('Detail Lokasi menampilkan semua sesi di lokasi itu saja', (
    tester,
  ) async {
    // Ukuran layar HP (390x844) agar riwayat di bawah peta ikut terlihat
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(tester, const LocationDetailScreen(location: _pasar));

    expect(find.text('Riwayat sesi di sini (2)'), findsOneWidget);
    expect(find.text('Lihat semua'), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
  });

  // ── Pilih jam: tetap mode ketik (keyboard) ──
  testWidgets('pilih jam memakai isian ketik 24 jam', (tester) async {
    TimeOfDay? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await pickTime24h(
              context,
              initialTime: const TimeOfDay(hour: 17, minute: 40),
              helpText: 'Rencana jam tutup',
            ),
            child: const Text('buka'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    expect(find.text('Rencana jam tutup'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets); // jam & menit diketik

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(result, const TimeOfDay(hour: 17, minute: 40));
  });
}
