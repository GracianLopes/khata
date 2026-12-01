import 'package:flutter_test/flutter_test.dart';
import 'package:khata/core/money.dart';

void main() {
  group('formatMoney', () {
    test('formats zero', () {
      expect(formatMoney(0), '₹0');
    });

    test('groups rupees in the Indian system', () {
      expect(formatMoney(1234567), '₹12,345.67');
      expect(formatMoney(10000000), '₹1,00,000');
      expect(formatMoney(100000), '₹1,000');
    });

    test('shows paise only when present', () {
      expect(formatMoney(5), '₹0.05');
      expect(formatMoney(50), '₹0.50');
      expect(formatMoney(105), '₹1.05');
    });

    test('can force decimals', () {
      expect(formatMoney(100000, forceDecimals: true), '₹1,000.00');
    });

    test('handles negatives', () {
      expect(formatMoney(-5000), '-₹50');
    });
  });

  group('parseMoneyToPaise', () {
    test('parses plain and grouped amounts', () {
      expect(parseMoneyToPaise('1234'), 123400);
      expect(parseMoneyToPaise('1,234.5'), 123450);
      expect(parseMoneyToPaise(' 12.34 '), 1234);
    });

    test('truncates beyond two decimals', () {
      expect(parseMoneyToPaise('12.345'), 1234);
    });

    test('returns zero for empty or invalid input', () {
      expect(parseMoneyToPaise(''), 0);
      expect(parseMoneyToPaise('abc'), 0);
      expect(parseMoneyToPaise('.'), 0);
    });

    test('round-trips with formatPaiseForInput', () {
      for (final paise in [0, 5, 50, 105, 12345, 999999]) {
        expect(parseMoneyToPaise(formatPaiseForInput(paise)), paise);
      }
    });
  });

  group('CurrencyInputFormatter', () {
    final formatter = CurrencyInputFormatter();

    TextEditingValue edit(String text) => formatter.formatEditUpdate(
          const TextEditingValue(),
          TextEditingValue(text: text),
        );

    test('accepts valid amounts', () {
      expect(edit('123.45').text, '123.45');
      expect(edit('0.5').text, '0.5');
    });

    test('rejects letters and extra decimals', () {
      expect(edit('12a').text, '');
      expect(edit('1.234').text, '');
    });
  });
}
