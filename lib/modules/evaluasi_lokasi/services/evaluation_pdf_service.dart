import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/format_rupiah.dart';
import '../models/evaluation_models.dart';

class EvaluationPdfService {
  const EvaluationPdfService();

  static const MethodChannel _downloadsChannel = MethodChannel(
    'com.example.lapakpindah/downloads',
  );

  Future<Uint8List> buildReportPdf(
    EvaluationReport report, {
    required String ownerName,
    required String periodLabel,
    DateTime? generatedAt,
  }) async {
    final timestamp = generatedAt ?? DateTime.now();
    final printedAt = DateFormat('dd/MM/yyyy HH:mm').format(timestamp);
    final rangeText = (report.from != null && report.to != null)
        ? '${report.from} s.d. ${report.to}'
        : periodLabel;

    final doc = pw.Document(
      title: 'Laporan Evaluasi Lokasi - LapakPindah',
      author: ownerName,
    );

    const accent = PdfColor.fromInt(0xFFB15F00);
    const ink = PdfColor.fromInt(0xFF111C2D);
    const muted = PdfColor.fromInt(0xFF565E74);
    const lightBg = PdfColor.fromInt(0xFFF9F9FF);
    const border = PdfColor.fromInt(0xFFDBC2B0);
    const green = PdfColor.fromInt(0xFF006948);
    const red = PdfColor.fromInt(0xFFBA1A1A);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'LapakPindah | Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: muted),
          ),
        ),
        build: (context) => [

          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: lightBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: border),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LAPORAN EVALUASI LOKASI',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: accent,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'LapakPindah - Rekapitulasi Profitabilitas UMKM',
                      style: const pw.TextStyle(fontSize: 10, color: muted),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Pemilik: $ownerName',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: ink,
                      ),
                    ),
                    pw.Text(
                      'Periode: $rangeText',
                      style: const pw.TextStyle(fontSize: 9, color: muted),
                    ),
                    pw.Text(
                      'Dicetak: $printedAt',
                      style: const pw.TextStyle(fontSize: 9, color: muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          pw.Row(
            children: [
              _summaryBox(
                label: 'Total Penjualan',
                value: formatRupiah(report.totalSales.toDouble()),
                valueColor: ink,
                border: border,
                muted: muted,
              ),
              pw.SizedBox(width: 10),
              _summaryBox(
                label: 'Total Pengeluaran',
                value: formatRupiah(report.totalExpense.toDouble()),
                valueColor: ink,
                border: border,
                muted: muted,
              ),
              pw.SizedBox(width: 10),
              _summaryBox(
                label: 'Total Laba Bersih',
                value: formatRupiah(report.totalProfit.toDouble()),
                valueColor: report.totalProfit >= 0 ? green : red,
                border: border,
                muted: muted,
              ),
            ],
          ),
          pw.SizedBox(height: 20),

          pw.Text(
            'Peringkat Performa Lokasi',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: ink,
            ),
          ),
          pw.SizedBox(height: 8),
          if (report.ranking.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: border),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'Belum ada data lokasi untuk periode ini.',
                style: const pw.TextStyle(fontSize: 10, color: muted),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: border, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(2.1),
                2: pw.FixedColumnWidth(32),
                3: pw.FlexColumnWidth(1.5),
                4: pw.FlexColumnWidth(1.5),
                5: pw.FlexColumnWidth(1.5),
                6: pw.FlexColumnWidth(1.7),
              },
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: ink),
              cellStyle: const pw.TextStyle(fontSize: 8.5, color: ink),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 6,
              ),
              cellAlignments: {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.center,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
              },
              headers: const [
                '#',
                'Lokasi',
                'Sesi',
                'Penjualan',
                'Pengeluaran',
                'Laba Total',
                'Rata-rata / Sesi',
              ],
              data: [
                for (var i = 0; i < report.ranking.length; i++)
                  [
                    '${i + 1}',
                    report.ranking[i].locationName,
                    '${report.ranking[i].sessionCount}',
                    formatRupiah(report.ranking[i].totalSales.toDouble()),
                    formatRupiah(report.ranking[i].totalExpense.toDouble()),
                    formatRupiah(report.ranking[i].profit.toDouble()),
                    formatRupiah(report.ranking[i].averageProfitPerSession),
                  ],
              ],
            ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Catatan: Data dihitung otomatis dari total penjualan dikurangi total pengeluaran tiap sesi pada periode terpilih.',
            style: const pw.TextStyle(fontSize: 8.5, color: muted),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<File> saveReportPdf(
    EvaluationReport report, {
    required String ownerName,
    required String periodLabel,
    DateTime? generatedAt,
    Directory? directoryOverride,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Penyimpanan file PDF ke perangkat hanya tersedia di aplikasi mobile/desktop.',
      );
    }

    final timestamp = generatedAt ?? DateTime.now();
    final bytes = await buildReportPdf(
      report,
      ownerName: ownerName,
      periodLabel: periodLabel,
      generatedAt: timestamp,
    );

    final baseDir =
        directoryOverride ?? await getApplicationDocumentsDirectory();
    final reportsDir = Directory(p.join(baseDir.path, 'reports'));
    if (!await reportsDir.exists()) {
      await reportsDir.create(recursive: true);
    }

    final stamp = DateFormat('yyyyMMdd_HHmmss').format(timestamp);
    final fileName = 'laporan_evaluasi_$stamp.pdf';
    final file = File(p.join(reportsDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    if (directoryOverride == null && Platform.isAndroid) {
      try {
        await _downloadsChannel.invokeMethod<String>('savePdfToDownloads', {
          'fileName': fileName,
          'bytes': bytes,
        });
      } on PlatformException {
        return file;
      } on MissingPluginException {
        return file;
      }
    }

    return file;
  }

  Future<void> shareReportPdf(File file, {required String periodLabel}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Laporan Evaluasi Lokasi LapakPindah ($periodLabel)',
        text:
            'Berikut laporan evaluasi performa lokasi jualan ($periodLabel) dari aplikasi LapakPindah.',
      ),
    );
  }

  pw.Widget _summaryBox({
    required String label,
    required String value,
    required PdfColor valueColor,
    required PdfColor border,
    required PdfColor muted,
  }) => pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: border),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: muted)),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    ),
  );
}
