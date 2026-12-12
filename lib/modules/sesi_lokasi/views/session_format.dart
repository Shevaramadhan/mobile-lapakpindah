// Format tanggal & jam sesi untuk tampilan Modul 1 (contoh di Figma:
// "06.10", "Min, 27 Sep 2026", "4 j 24 m"). Nama hari & bulan ditulis
// sendiri agar tidak bergantung pada data locale intl.

const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _months = [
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

String _twoDigits(int n) => n.toString().padLeft(2, '0');

/// 06.10
String formatClock(DateTime time) =>
    '${_twoDigits(time.hour)}.${_twoDigits(time.minute)}';

/// Min, 27 Sep 2026
String formatDay(DateTime date) =>
    '${_days[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]} ${date.year}';

/// 27 Sep
String formatShortDay(DateTime date) =>
    '${date.day} ${_months[date.month - 1]}';

/// 4 j 24 m (jam & menit). Kurang dari 1 jam: "35 m".
String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  return hours == 0 ? '$minutes m' : '$hours j $minutes m';
}

/// "terakhir hari ini" / "terakhir 27 Sep"
String formatLastSession(DateTime date, DateTime now) {
  final isToday =
      date.year == now.year && date.month == now.month && date.day == now.day;
  return isToday ? 'terakhir hari ini' : 'terakhir ${formatShortDay(date)}';
}

/// Gabungkan tanggal dari [date] dengan jam:menit pilihan pengguna.
DateTime withClock(DateTime date, int hour, int minute) =>
    DateTime(date.year, date.month, date.day, hour, minute);
