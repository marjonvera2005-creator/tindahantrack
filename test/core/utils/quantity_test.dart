import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/parse_result.dart';
import 'package:tindahantrack/core/utils/quantity.dart';
import 'package:tindahantrack/models/enums.dart';

void main() {
  const pc = ProductUnit.piece;
  const kg = ProductUnit.kilogram;

  group('Quantity.parse for whole-number units', () {
    test('accepts whole numbers', () {
      expect(Quantity.parse('24', pc).value, 24000);
      expect(Quantity.parse('1,200', pc).value, 1200000);
    });

    test('accepts a zero decimal part', () {
      expect(Quantity.parse('2.0', pc).value, 2000);
      expect(Quantity.parse('2.', pc).value, 2000);
    });

    test('rejects real decimals', () {
      expect(Quantity.parse('1.5', pc).error, InputError.wholeNumberOnly);
      expect(Quantity.parse('0.001', pc).error, InputError.wholeNumberOnly);
    });

    test('rejects zero unless allowed', () {
      expect(Quantity.parse('0', pc).error, InputError.notPositive);
      expect(Quantity.parse('0', pc, allowZero: true).value, 0);
    });

    test('rejects empty, letters and negatives', () {
      expect(Quantity.parse('', pc).error, InputError.empty);
      expect(Quantity.parse('two', pc).error, InputError.invalid);
      expect(Quantity.parse('-3', pc).error, InputError.invalid);
    });
  });

  group('Quantity.parse for weight units', () {
    test('accepts up to 3 decimals', () {
      expect(Quantity.parse('1.25', kg).value, 1250);
      expect(Quantity.parse('0.5', kg).value, 500);
      expect(Quantity.parse('.333', kg).value, 333);
      expect(Quantity.parse('0.001', kg).value, 1);
      expect(Quantity.parse('2.500', kg).value, 2500);
    });

    test('rejects more than 3 decimals', () {
      expect(Quantity.parse('1.2345', kg).error, InputError.tooManyDecimals);
    });

    test('trailing zeros beyond 3 places are fine', () {
      expect(Quantity.parse('1.25000', kg).value, 1250);
    });

    test('rejects values above the limit', () {
      expect(Quantity.parse('1000000', kg).error, InputError.tooLarge);
      expect(Quantity.parse('999999.999', kg).value, 999999999);
    });
  });

  group('Quantity.format', () {
    test('singular and plural labels', () {
      expect(Quantity.format(1000, pc), '1 pc');
      expect(Quantity.format(24000, pc), '24 pcs');
      expect(Quantity.format(0, pc), '0 pcs');
      expect(Quantity.format(1000, ProductUnit.box), '1 box');
      expect(Quantity.format(3000, ProductUnit.box), '3 boxes');
    });

    test('trims trailing zeros and groups thousands', () {
      expect(Quantity.format(1250, kg), '1.25 kg');
      expect(Quantity.format(500, kg), '0.5 kg');
      expect(Quantity.format(5, kg), '0.005 kg');
      expect(Quantity.format(1200000, ProductUnit.sachet), '1,200 sachets');
      expect(Quantity.format(1250, kg, withUnit: false), '1.25');
    });

    test('signed movements', () {
      expect(Quantity.formatSigned(24000, pc), '+24 pcs');
      expect(Quantity.formatSigned(-2000, pc), '-2 pcs');
      expect(Quantity.formatSigned(-1000, pc), '-1 pc');
    });

    test('toInputString round-trips through parse', () {
      for (final m in [1, 5, 250, 1250, 24000, 999999999]) {
        expect(Quantity.parse(Quantity.toInputString(m), kg).value, m);
      }
      expect(Quantity.toInputString(24000), '24');
    });
  });

  test('ProductUnit.fromCode matches stored codes', () {
    for (final u in ProductUnit.values) {
      expect(ProductUnit.fromCode(u.code), u);
    }
    expect(() => ProductUnit.fromCode('liter'), throwsArgumentError);
  });
}
