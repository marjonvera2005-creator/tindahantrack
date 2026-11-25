import 'package:intl/intl.dart';

import '../constants/app_constants.dart';
import 'parse_result.dart';

/// Money helpers. All amounts are whole centavos (`int`). Never `double`.
abstract final class Money {
  // intl has no en_PH number data, so the plain English pattern is used with
  // the peso sign. Result: ₱1,234.50
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en',
    symbol: AppConstants.currencySymbol,
    decimalDigits: 2,
  );

  static final RegExp _pattern = RegExp(r'^(\d*)(?:\.(\d*))?$');

  /// "₱1,234.50". Negative values show as "-₱12.00".
  static String format(int centavos) => _currency.format(centavos / 100);

  /// "12.50" for prefilling inputs (no peso sign, no commas).
  static String toInputString(int centavos) {
    final pesos = centavos ~/ 100;
    final cents = (centavos % 100).toString().padLeft(2, '0');
    return '$pesos.$cents';
  }

  /// Parses what the owner typed into centavos without using floating point.
  ///
  /// Accepts "12", "12.5", "12.50", ".5", "1,234.50", "₱ 12.50".
  /// Rejects more than 2 decimals, letters, negatives and empty input.
  static ParseResult<int> parse(
    String input, {
    bool allowZero = true,
    int max = AppConstants.maxAmountCentavos,
  }) {
    final cleaned = input
        .replaceAll(AppConstants.currencySymbol, '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();
    if (cleaned.isEmpty) return const ParseResult.fail(InputError.empty);

    final match = _pattern.firstMatch(cleaned);
    if (match == null) return const ParseResult.fail(InputError.invalid);

    final whole = match.group(1) ?? '';
    final fraction = match.group(2) ?? '';
    if (whole.isEmpty && fraction.isEmpty) {
      return const ParseResult.fail(InputError.invalid);
    }
    if (fraction.length > 2) {
      return const ParseResult.fail(InputError.tooManyDecimals);
    }
    // Guards against int overflow before parsing.
    if (whole.replaceFirst(RegExp(r'^0+'), '').length > 12) {
      return const ParseResult.fail(InputError.tooLarge);
    }

    final pesos = whole.isEmpty ? 0 : int.parse(whole);
    final cents = int.parse(fraction.padRight(2, '0'));
    final value = pesos * 100 + cents;

    if (value > max) return const ParseResult.fail(InputError.tooLarge);
    if (!allowZero && value == 0) {
      return const ParseResult.fail(InputError.notPositive);
    }
    return ParseResult.ok(value);
  }

  /// Price x quantity, rounded half up to the nearest centavo.
  ///
  /// [unitPriceCentavos] is the price for ONE unit (1 pc, 1 kg).
  /// [quantityMilli] is in thousandths of a unit (1.25 kg = 1250).
  /// Example: ₱54.00/kg x 0.333 kg = 5400 x 333 / 1000 = 1798.2 -> 1798.
  static int lineTotal(int unitPriceCentavos, int quantityMilli) {
    if (unitPriceCentavos < 0 || quantityMilli < 0) {
      throw ArgumentError('Price and quantity must not be negative.');
    }
    const half = AppConstants.milliPerUnit ~/ 2;
    return (unitPriceCentavos * quantityMilli + half) ~/
        AppConstants.milliPerUnit;
  }
}
