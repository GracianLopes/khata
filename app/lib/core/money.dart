import 'package:flutter/services.dart';

/// Formats an integer amount of paise into an Indian-grouped rupee string,
/// e.g. 1234567 -> "₹12,345.67".
String formatMoney(int paise, {String symbol = '₹', bool forceDecimals = false}) {
  final negative = paise < 0;
  final abs = paise.abs();
  final rupees = abs ~/ 100;
  final fraction = abs % 100;
  final grouped = _groupIndian(rupees);
  final showDecimals = forceDecimals || fraction != 0;
  final body = showDecimals
      ? '$grouped.${fraction.toString().padLeft(2, '0')}'
      : grouped;
  return '${negative ? '-' : ''}$symbol$body';
}

/// Parses a user-typed rupee string (may contain commas/spaces) into paise.
/// Returns 0 for empty or invalid input. Never uses floating point.
int parseMoneyToPaise(String input) {
  final cleaned = input.replaceAll(RegExp(r'[^0-9.]'), '');
  if (cleaned.isEmpty) return 0;
  final parts = cleaned.split('.');
  final rupees = int.tryParse(parts.first.isEmpty ? '0' : parts.first) ?? 0;
  var frac = parts.length > 1 ? parts[1] : '';
  if (frac.length > 2) frac = frac.substring(0, 2);
  frac = frac.padRight(2, '0');
  final paise = int.tryParse(frac.isEmpty ? '0' : frac) ?? 0;
  return rupees * 100 + paise;
}

/// Renders paise for an editable text field, e.g. 12345 -> "123.45".
String formatPaiseForInput(int paise) {
  final rupees = paise ~/ 100;
  final fraction = paise % 100;
  if (fraction == 0) return rupees.toString();
  return '$rupees.${fraction.toString().padLeft(2, '0')}';
}

String _groupIndian(int value) {
  final s = value.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$last3';
}

/// Restricts input to a non-negative rupee amount with at most two decimals.
class CurrencyInputFormatter extends TextInputFormatter {
  static final _pattern = RegExp(r'^\d{0,12}(\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(',', '');
    if (text.isEmpty) return newValue.copyWith(text: '');
    if (_pattern.hasMatch(text)) {
      return newValue.copyWith(text: text);
    }
    return oldValue;
  }
}
