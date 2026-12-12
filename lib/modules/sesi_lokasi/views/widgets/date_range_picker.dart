import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';

/// Kalender pilih rentang tanggal untuk filter Riwayat Sesi.
///
/// Memakai `showDateRangePicker` bawaan Flutter, dengan:
/// - tulisan berbahasa Indonesia (nama bulan, hari, tombol "Simpan"/"Tutup");
/// - header putih seperti AppBar aplikasi, teks oranye tua;
/// - tanpa ikon pensil (hanya mode kalender, agar sederhana).
/// Hasil: rentang pilihan, atau null jika ditutup tanpa menyimpan.
Future<DateTimeRange?> pickDateRange(
  BuildContext context, {
  DateTimeRange? initialRange,
}) {
  final now = DateTime.now();
  final colorScheme = Theme.of(context).colorScheme;
  final textTheme = Theme.of(context).textTheme;

  return showDateRangePicker(
    context: context,
    firstDate: DateTime(now.year - 2),
    lastDate: now,
    initialDateRange: initialRange,
    initialEntryMode: DatePickerEntryMode.calendarOnly,
    helpText: 'Pilih rentang tanggal',
    saveText: 'Simpan',
    builder: (context, child) => Localizations.override(
      context: context,
      // Ganti teks bawaan (bahasa Inggris) hanya untuk kalender ini
      delegates: const [_IndonesianMaterialLocalizations.delegate],
      child: Theme(
        data: Theme.of(context).copyWith(
          datePickerTheme: DatePickerThemeData(
            rangePickerBackgroundColor: colorScheme.surface,
            rangePickerHeaderBackgroundColor: colorScheme.surface,
            // Warna judul, tanggal terpilih, tombol Tutup & Simpan
            rangePickerHeaderForegroundColor: colorScheme.onPrimaryContainer,
            rangePickerHeaderHeadlineStyle: textTheme.titleLarge,
            rangePickerHeaderHelpStyle: textTheme.labelLarge,
          ),
        ),
        child: child!,
      ),
    ),
  );
}

const _monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];
const _shortMonthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _weekdayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

/// Teks kalender berbahasa Indonesia. Ditulis sendiri (tanpa paket
/// flutter_localizations) agar cukup diubah di folder Modul 1.
class _IndonesianMaterialLocalizations extends DefaultMaterialLocalizations {
  const _IndonesianMaterialLocalizations();

  static const LocalizationsDelegate<MaterialLocalizations> delegate =
      _IndonesianMaterialLocalizationsDelegate();

  // ── Nama hari & bulan ──
  @override
  List<String> get narrowWeekdays => const [
    'M', // Minggu (kolom pertama)
    'S',
    'S',
    'R',
    'K',
    'J',
    'S',
  ];

  /// Desember 2026
  @override
  String formatMonthYear(DateTime date) =>
      '${_monthNames[date.month - 1]} ${date.year}';

  /// 2 Des
  @override
  String formatShortMonthDay(DateTime date) =>
      '${date.day} ${_shortMonthNames[date.month - 1]}';

  /// 2 Des 2026
  @override
  String formatShortDate(DateTime date) =>
      '${formatShortMonthDay(date)} ${date.year}';

  /// Rab, 2 Des
  @override
  String formatMediumDate(DateTime date) =>
      '${_weekdayNames[date.weekday - 1].substring(0, 3)}, '
      '${formatShortMonthDay(date)}';

  /// Rabu, 2 Desember 2026
  @override
  String formatFullDate(DateTime date) =>
      '${_weekdayNames[date.weekday - 1]}, ${date.day} '
      '${_monthNames[date.month - 1]} ${date.year}';

  // ── Teks tombol & label ──
  @override
  String get saveButtonLabel => 'Simpan';
  @override
  String get cancelButtonLabel => 'Batal';
  @override
  String get okButtonLabel => 'OK';
  @override
  String get closeButtonLabel => 'Tutup';
  @override
  String get closeButtonTooltip => 'Tutup';
  @override
  String get dateRangePickerHelpText => 'Pilih rentang tanggal';
  @override
  String get dateRangeStartLabel => 'Tanggal mulai';
  @override
  String get dateRangeEndLabel => 'Tanggal akhir';
  @override
  String get unspecifiedDateRange => 'Rentang tanggal';
  @override
  String get currentDateLabel => 'Hari ini';
}

class _IndonesianMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _IndonesianMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const _IndonesianMaterialLocalizations());

  @override
  bool shouldReload(_IndonesianMaterialLocalizationsDelegate old) => false;
}
