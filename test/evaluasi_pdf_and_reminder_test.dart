import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lapakpindah/core/services/notification_service.dart';
import 'package:lapakpindah/core/theme/app_theme.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/evaluation_models.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_series.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/models/profit_target.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/evaluation_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/repositories/profit_target_repository.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/services/evaluation_pdf_service.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/services/weekly_reminder_service.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/view_models/evaluation_view_model.dart';
import 'package:lapakpindah/modules/evaluasi_lokasi/views/evaluation_screen.dart';
import 'package:lapakpindah/modules/sesi_lokasi/models/location.dart';
import 'package:lapakpindah/modules/sesi_lokasi/repositories/location_repository.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeLocations extends LocationRepository {
  @override
  Future<List<Location>> fetchAll() async => const [
    Location(id: 'cfd', name: 'CFD Jam Gadang'),
    Location(id: 'kantor', name: 'Area Perkantoran'),
  ];
}

class _FakeTargets extends ProfitTargetRepository {
  @override
  Future<List<ProfitTarget>> fetchAll() async => const [];
  @override
  Future<ProfitTarget> save(String locationId, int amount) async =>
      ProfitTarget(id: 1, locationId: locationId, amount: amount);
  @override
  Future<void> delete(int id) async {}
}

class _FakeEvaluationRepo extends EvaluationRepository {
  @override
  Future<List<SessionProfit>> fetchSessions() async => [
    SessionProfit(
      id: 's1',
      locationId: 'cfd',
      date: DateTime(2026, 12, 1),
      revenue: 400000,
      expense: 120000,
    ),
  ];
}

class _FakePdfService extends EvaluationPdfService {
  _FakePdfService({required this.dummyPath});

  final String dummyPath;
  Completer<void>? gate;
  bool failSave = false;
  bool failShare = false;
  int saveCalls = 0;
  int shareCalls = 0;
  String? lastSharedPeriod;

  @override
  Future<File> saveReportPdf(
    EvaluationReport report, {
    required String ownerName,
    required String periodLabel,
    DateTime? generatedAt,
    Directory? directoryOverride,
  }) async {
    saveCalls++;
    if (gate != null) await gate!.future;
    if (failSave) throw StateError('Gagal menulis file PDF');
    return File(dummyPath);
  }

  @override
  Future<void> shareReportPdf(File file, {required String periodLabel}) async {
    shareCalls++;
    lastSharedPeriod = periodLabel;
    if (failShare) throw StateError('Share sheet gagal');
  }
}

class _FakeReminderService implements WeeklyReminderService {
  _FakeReminderService({this.enabled = false});

  bool enabled;
  bool failToggle = false;
  bool failPreview = false;
  int setCalls = 0;
  int previewCalls = 0;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool value) async {
    setCalls++;
    if (failToggle) throw StateError('Izin notifikasi ditolak');
    enabled = value;
  }

  @override
  Future<void> sendPreview() async {
    previewCalls++;
    if (failPreview) throw StateError('Notifikasi gagal ditampilkan');
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('EvaluationPdfService (FR-19)', () {
    const service = EvaluationPdfService();

    test(
      'buildReportPdf menghasilkan dokumen PDF valid untuk laporan berisi data',
      () async {
        const report = EvaluationReport(
          from: '2026-11-25',
          to: '2026-12-01',
          ranking: [
            LocationRanking(
              locationId: 'cfd',
              locationName: 'CFD Jam Gadang',
              sessionCount: 3,
              totalSales: 1200000,
              totalExpense: 300000,
              profit: 900000,
              averageProfitPerSession: 300000,
            ),
            LocationRanking(
              locationId: 'kantor',
              locationName: 'Area Perkantoran',
              sessionCount: 1,
              totalSales: 100000,
              totalExpense: 150000,
              profit: -50000,
              averageProfitPerSession: -50000,
            ),
          ],
          totalSales: 1300000,
          totalExpense: 450000,
          totalProfit: 850000,
        );

        final bytes = await service.buildReportPdf(
          report,
          ownerName: 'Bang Radit',
          periodLabel: '7 Hari Terakhir',
          generatedAt: DateTime(2026, 12, 1, 21, 0),
        );

        expect(bytes.length, greaterThan(500));
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      },
    );

    test('buildReportPdf tetap valid saat daftar lokasi kosong', () async {
      const report = EvaluationReport(
        from: null,
        to: null,
        ranking: [],
        totalSales: 0,
        totalExpense: 0,
        totalProfit: 0,
      );

      final bytes = await service.buildReportPdf(
        report,
        ownerName: 'Pemilik Lapak',
        periodLabel: 'Semua Riwayat',
        generatedAt: DateTime(2026, 12, 1, 10, 30),
      );

      expect(bytes.length, greaterThan(300));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test(
      'saveReportPdf menulis file ke subfolder reports dengan timestamp',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'lapakpindah_pdf_test_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        const report = EvaluationReport(
          from: '2026-11-25',
          to: '2026-12-01',
          ranking: [
            LocationRanking(
              locationId: 'cfd',
              locationName: 'CFD Jam Gadang',
              sessionCount: 2,
              totalSales: 500000,
              totalExpense: 100000,
              profit: 400000,
              averageProfitPerSession: 200000,
            ),
          ],
          totalSales: 500000,
          totalExpense: 100000,
          totalProfit: 400000,
        );

        final file = await service.saveReportPdf(
          report,
          ownerName: 'Bang Radit',
          periodLabel: '7 Hari Terakhir',
          generatedAt: DateTime(2026, 12, 1, 21, 5, 9),
          directoryOverride: tempDir,
        );

        expect(await file.exists(), isTrue);
        expect(p.basename(file.parent.path), 'reports');
        expect(p.basename(file.path), 'laporan_evaluasi_20261201_210509.pdf');
        final bytes = await file.readAsBytes();
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      },
    );
  });

  group('NotificationService.nextWeeklySchedule (FR-20)', () {
    late tz.Location wib;

    setUpAll(() {
      NotificationService.ensureTimeZonesInitialized();
      wib = tz.getLocation('Asia/Jakarta');
    });

    test('Sabtu pagi dijadwalkan ke Minggu esok pukul 21:00', () {
      // 2026-11-28 adalah Sabtu
      final next = NotificationService.nextWeeklySchedule(
        now: DateTime(2026, 11, 28, 10, 0),
        location: wib,
      );
      expect(next.weekday, DateTime.sunday);
      expect(next.year, 2026);
      expect(next.month, 11);
      expect(next.day, 29);
      expect(next.hour, 21);
      expect(next.minute, 0);
    });

    test('Minggu pukul 20:59 dijadwalkan hari yang sama pukul 21:00', () {
      // 2026-11-29 adalah Minggu
      final next = NotificationService.nextWeeklySchedule(
        now: DateTime(2026, 11, 29, 20, 59),
        location: wib,
      );
      expect(next.year, 2026);
      expect(next.month, 11);
      expect(next.day, 29);
      expect(next.hour, 21);
      expect(next.minute, 0);
    });

    test('Minggu tepat pukul 21:00 atau lewat melompat ke Minggu depan', () {
      final exact = NotificationService.nextWeeklySchedule(
        now: DateTime(2026, 11, 29, 21, 0),
        location: wib,
      );
      expect(exact.year, 2026);
      expect(exact.month, 12);
      expect(exact.day, 6);
      expect(exact.hour, 21);

      final after = NotificationService.nextWeeklySchedule(
        now: DateTime(2026, 11, 29, 21, 30),
        location: wib,
      );
      expect(after.year, 2026);
      expect(after.month, 12);
      expect(after.day, 6);
      expect(after.hour, 21);
    });

    test('pergantian tahun tetap memilih Minggu berikutnya dengan tepat', () {
      // 2026-12-27 adalah Minggu
      final next = NotificationService.nextWeeklySchedule(
        now: DateTime(2026, 12, 27, 22, 0),
        location: wib,
      );
      expect(next.weekday, DateTime.sunday);
      expect(next.year, 2027);
      expect(next.month, 1);
      expect(next.day, 3);
      expect(next.hour, 21);
      expect(next.minute, 0);
    });
  });

  group('EvaluationViewModel — FR-19 & FR-20', () {
    late _FakePdfService pdfService;
    late _FakeReminderService reminderService;
    late EvaluationViewModel vm;

    setUp(() async {
      pdfService = _FakePdfService(
        dummyPath: '/tmp/reports/laporan_evaluasi_test.pdf',
      );
      reminderService = _FakeReminderService(enabled: true);
      vm = EvaluationViewModel(
        locationsRepository: _FakeLocations(),
        repository: _FakeEvaluationRepo(),
        targetsRepository: _FakeTargets(),
        pdfService: pdfService,
        reminderService: reminderService,
        now: () => DateTime(2026, 12, 1),
      );
      await vm.load();
    });

    test('load membaca status awal pengingat mingguan', () async {
      await Future<void>.delayed(Duration.zero);
      expect(vm.weeklyReminderEnabled, isTrue);
    });

    test(
      'exportPdf menolak double-tap saat sedang memproses dan menyimpan path',
      () async {
        pdfService.gate = Completer<void>();
        final firstFuture = vm.exportPdf(ownerName: 'Bang Radit');
        expect(vm.exportingPdf, isTrue);

        // Panggilan kedua saat ekspor aktif harus langsung ditolak
        final duplicate = await vm.exportPdf(ownerName: 'Bang Radit');
        expect(duplicate, isNull);
        expect(pdfService.saveCalls, 1);

        pdfService.gate!.complete();
        final file = await firstFuture;
        expect(file?.path, '/tmp/reports/laporan_evaluasi_test.pdf');
        expect(
          vm.lastExportedPdfPath,
          '/tmp/reports/laporan_evaluasi_test.pdf',
        );
        expect(vm.exportingPdf, isFalse);
      },
    );

    test('exportPdf mereset state loading meski gagal', () async {
      pdfService.failSave = true;
      final file = await vm.exportPdf(ownerName: 'Bang Radit');
      expect(file, isNull);
      expect(vm.exportingPdf, isFalse);
    });

    test('sharePdf meneruskan periodLabel yang aktif', () async {
      await vm.selectPeriod(EvaluationPeriod.month);
      final ok = await vm.sharePdf(File('/tmp/laporan.pdf'));
      expect(ok, isTrue);
      expect(pdfService.shareCalls, 1);
      expect(pdfService.lastSharedPeriod, 'Bulan Ini');

      pdfService.failShare = true;
      expect(await vm.sharePdf(File('/tmp/laporan.pdf')), isFalse);
    });

    test(
      'toggleWeeklyReminder memperbarui state dan menangani error',
      () async {
        final disabled = await vm.toggleWeeklyReminder(false);
        expect(disabled, isTrue);
        expect(vm.weeklyReminderEnabled, isFalse);
        expect(reminderService.enabled, isFalse);

        reminderService.failToggle = true;
        final failed = await vm.toggleWeeklyReminder(true);
        expect(failed, isFalse);
        expect(vm.weeklyReminderEnabled, isFalse);
        expect(vm.updatingReminder, isFalse);
      },
    );

    test('sendWeeklyReminderPreview memanggil service preview', () async {
      expect(await vm.sendWeeklyReminderPreview(), isTrue);
      expect(reminderService.previewCalls, 1);

      reminderService.failPreview = true;
      expect(await vm.sendWeeklyReminderPreview(), isFalse);
    });
  });

  group('EvaluationScreen widget — FR-19 & FR-20', () {
    testWidgets(
      'ekspor PDF menampilkan SnackBar Bagikan & toggle pengingat mingguan bekerja',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final pdfService = _FakePdfService(
          dummyPath: '/storage/reports/laporan_evaluasi_test.pdf',
        );
        final reminderService = _FakeReminderService(enabled: false);
        final vm = EvaluationViewModel(
          locationsRepository: _FakeLocations(),
          repository: _FakeEvaluationRepo(),
          targetsRepository: _FakeTargets(),
          pdfService: pdfService,
          reminderService: reminderService,
          now: () => DateTime(2026, 12, 1),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<EvaluationViewModel>.value(
            value: vm,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const EvaluationScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Uji FR-19: Ekspor Laporan PDF + tombol Bagikan di SnackBar
        await tester.scrollUntilVisible(find.text('Ekspor Laporan PDF'), 200);
        await tester.tap(find.text('Ekspor Laporan PDF'));
        await tester.pumpAndSettle();

        expect(pdfService.saveCalls, 1);
        expect(
          find.text('Laporan PDF tersimpan: laporan_evaluasi_test.pdf'),
          findsOneWidget,
        );
        await tester.tap(find.text('Bagikan'));
        await tester.pumpAndSettle();
        expect(pdfService.shareCalls, 1);

        // Uji FR-20: Toggle pengingat mingguan + tombol Tes Notifikasi
        await tester.scrollUntilVisible(find.text('Tes Notifikasi'), 200);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        expect(reminderService.enabled, isTrue);
        expect(vm.weeklyReminderEnabled, isTrue);
        expect(
          find.text('Pengingat mingguan aktif: setiap Minggu pukul 21:00 WIB'),
          findsOneWidget,
        );

        ScaffoldMessenger.of(tester.element(find.byType(EvaluationScreen)))
            .hideCurrentSnackBar();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tes Notifikasi'));
        await tester.pumpAndSettle();
        expect(reminderService.previewCalls, 1);
        expect(
          find.text('Notifikasi pengingat evaluasi dikirim.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
