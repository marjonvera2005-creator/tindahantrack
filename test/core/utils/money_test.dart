import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/money.dart';
import 'package:tindahantrack/core/utils/parse_result.dart';

void main() {
  group('Money.parse', () {
    test('accepts whole pesos', () {
      expect(Money.parse('12').value, 1200);
      expect(Money.parse('0').value, 0);
    });

    test('accepts 1 and 2 decimals without float errors', () {
      expect(Money.parse('12.5').value, 1250);
      expect(Money.parse('12.50').value, 1250);
      expect(Money.parse('0.1').value, 10);
      expect(Money.parse('0.29').value, 29);
      expect(Money.parse('19.99').value, 1999);
      expect(Money.parse('.5').value, 50);
      expect(Money.parse('12.').value, 1200);
    });

    test('ignores peso sign, commas and spaces', () {
      expect(Money.parse('₱ 1,234.50').value, 123450);
      expect(Money.parse(' 7 ').value, 700);
    });

    test('rejects bad input with a reason', () {
      expect(Money.parse('').error, InputError.empty);
      expect(Money.parse('   ').error, InputError.empty);
      expect(Money.parse('abc').error, InputError.invalid);
      expect(Money.parse('-5').error, InputError.invalid);
      expect(Money.parse('1.2.3').error, InputError.invalid);
      expect(Money.parse('.').error, InputError.invalid);
      expect(Money.parse('1.234').error, InputError.tooManyDecimals);
    });

    test('rejects zero when not allowed', () {
      expect(Money.parse('0', allowZero: false).error, InputError.notPositive);
      expect(Money.parse('0.00', allowZero: false).error,
          InputError.notPositive);
    });

    test('rejects amounts above the limit', () {
      expect(Money.parse('10000000').error, InputError.tooLarge);
      expect(Money.parse('99999999999999999999').error, InputError.tooLarge);
      expect(Money.parse('1000000', max: 99999999).error, InputError.tooLarge);
      expect(Money.parse('999999.99', max: 99999999).value, 99999999);
    });
  });

  group('Money.format', () {
    test('formats centavos as pesos', () {
      expect(Money.format(0), '₱0.00');
      expect(Money.format(5), '₱0.05');
      expect(Money.format(1250), '₱12.50');
      expect(Money.format(123450), '₱1,234.50');
      expect(Money.format(999999999), '₱9,999,999.99');
    });

    test('toInputString round-trips through parse', () {
      for (final c in [0, 5, 50, 1250, 123450, 99999999]) {
        expect(Money.parse(Money.toInputString(c)).value, c);
      }
      expect(Money.toInputString(1205), '12.05');
    });
  });

  group('Money.lineTotal', () {
    test('whole units', () {
      expect(Money.lineTotal(2000, 3000), 6000); // 3 x ₱20.00
    });

    test('decimal kg, rounded half up', () {
      expect(Money.lineTotal(5400, 333), 1798); // 1798.2 -> 1798
      expect(Money.lineTotal(5400, 250), 1350); // exactly ₱13.50
      expect(Money.lineTotal(1, 500), 1); // 0.5 -> 1 (half up)
      expect(Money.lineTotal(1, 499), 0); // 0.499 -> 0
    });

    test('largest allowed values do not overflow', () {
      expect(Money.lineTotal(99999999, 999999999), 99999998900000);
    });

    test('rejects negatives', () {
      expect(() => Money.lineTotal(-1, 1000), throwsArgumentError);
      expect(() => Money.lineTotal(100, -1), throwsArgumentError);
    });
  });
}
