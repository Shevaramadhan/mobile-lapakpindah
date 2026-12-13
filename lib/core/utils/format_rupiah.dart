import 'package:intl/intl.dart';

String formatRupiah(num amount) {
  return NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);
}

String formatCompactRupiah(double value) => value.abs() >= 1000000
    ? 'Rp ${(value / 1000000).toStringAsFixed(1).replaceAll('.', ',')}jt'
    : 'Rp ${(value / 1000).round()}rb';
