import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

final NumberFormat _vndNumberFormat = NumberFormat.decimalPattern('vi_VN');
final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');
final DateFormat _monthYearFormat = DateFormat('MM/yy');

/// Must be called once in `main()` before formatting localized dates.
Future<void> initLocaleFormatting() async {
  await initializeDateFormatting('vi_VN');
}

/// Formats an integer amount in VND, e.g. `300000` -> `"300.000 đ"`.
String formatVnd(int amount) {
  final formatted = _vndNumberFormat.format(amount.abs());
  return amount < 0 ? '-$formatted đ' : '$formatted đ';
}

/// Formats an integer amount in VND with explicit `+` / `-` sign.
String formatVndSigned(int amount) {
  if (amount == 0) return '0 đ';
  final formatted = _vndNumberFormat.format(amount.abs());
  return amount > 0 ? '+$formatted đ' : '-$formatted đ';
}

/// Formats large VND values compactly for chart axes, e.g. `1200000` -> `"1,2 tr"`.
String formatCompactVnd(int amount) {
  final abs = amount.abs();
  final sign = amount < 0 ? '-' : '';
  if (abs >= 1000000000) {
    return '$sign${_compactDecimal(abs / 1000000000)} tỷ';
  }
  if (abs >= 1000000) {
    return '$sign${_compactDecimal(abs / 1000000)} tr';
  }
  if (abs >= 1000) {
    return '$sign${_compactDecimal(abs / 1000)} k';
  }
  return '$sign$abs đ';
}

String _compactDecimal(double value) {
  final rounded = (value * 10).round() / 10;
  if (rounded == rounded.roundToDouble()) {
    return rounded.toInt().toString();
  }
  return rounded.toStringAsFixed(1).replaceAll('.', ',');
}

/// Formats a [DateTime] as `dd/MM/yyyy`.
String formatDate(DateTime date) => _dateFormat.format(date);

/// Formats a [DateTime] as `dd/MM/yyyy HH:mm`.
String formatDateTime(DateTime date) => _dateTimeFormat.format(date);

/// Formats a [DateTime] as `MM/yy` for monthly chart labels.
String formatMonthYear(DateTime date) => _monthYearFormat.format(date);

/// Formats a [DateTime] as relative Vietnamese text, e.g. `"5 phút trước"`.
String formatRelativeTime(DateTime date, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final diff = reference.difference(date);

  if (diff.isNegative || diff.inSeconds < 60) {
    return 'Vừa xong';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes} phút trước';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours} giờ trước';
  }
  if (diff.inDays < 7) {
    return '${diff.inDays} ngày trước';
  }
  return formatDate(date);
}
