import 'package:intl/intl.dart';

import '../../models/enums.dart';
import '../constants/app_constants.dart';
import 'parse_result.dart';

/// Quantity helpers. Quantities are whole "milli-units" (`int`):
/// 24 pcs = 24000, 1.25 kg = 1250. Never `double`.
abstract final class Quantity {
  static const int _milli = AppConstants.milliPerUnit;
  static final NumberFormat _grouping = NumberFormat('#,##0', 'en');
  static final RegExp _pattern = RegExp(r'^(\d*)(?:\.(\d*))?$');

  /// Converts whole units to milli-units: 24 -> 24000.
  static int fromUnits(int units) => units * _milli;

  /// True if [milli] is a whole number of units.
  static bool isWhole(int milli) => milli % _milli == 0;

  /// "24 pcs", "1 pc", "1.25 kg", "1,200 sachets". Trailing zeros removed.
  static String format(int milli, ProductUnit unit, {bool withUnit = true}) {
    final number = _number(milli.abs());
    final sign = milli < 0 ? '-' : '';
    if (!withUnit) return '$sign$number';
    final label = unit.labelFor(isOne: milli.abs() == _milli);
    return '$sign$number $label';
  }

  /// "+24 pcs" or "-2 pcs" for stock movements.
  static String formatSigned(int deltaMilli, ProductUnit unit) {
    final text = format(deltaMilli.abs(), unit);
    return deltaMilli >= 0 ? '+$text' : '-$text';
  }

  /// "1.25" for prefilling inputs (no grouping, no unit).
  static String toInputString(int milli) {
    final whole = milli ~/ _milli;
    final fraction = _fraction(milli % _milli);
    return fraction.isEmpty ? '$whole' : '$whole.$fraction';
  }

  /// Parses what the owner typed for [unit] into milli-units.
  ///
  /// Whole-number units (pcs, packs...) reject decimals, unless the decimal
  /// part is zero ("2.0" is accepted as 2). Weight units allow 3 decimals.
  static ParseResult<int> parse(
    String input,
    ProductUnit unit, {
    bool allowZero = false,
    int max = AppConstants.maxQuantityMilli,
  }) {
    final cleaned = input.replaceAll(',', '').replaceAll(' ', '').trim();
    if (cleaned.isEmpty) return const ParseResult.fail(InputError.empty);

    final match = _pattern.firstMatch(cleaned);
    if (match == null) return const ParseResult.fail(InputError.invalid);

    final whole = match.group(1) ?? '';
    final fraction = match.group(2) ?? '';
    if (whole.isEmpty && fraction.isEmpty) {
      return const ParseResult.fail(InputError.invalid);
    }

    final fractionDigits = fraction.replaceFirst(RegExp(r'0+$'), '');
    if (!unit.allowsDecimal && fractionDigits.isNotEmpty) {
      return const ParseResult.fail(InputError.wholeNumberOnly);
    }
    if (fractionDigits.length > AppConstants.quantityDecimals) {
      return const ParseResult.fail(InputError.tooManyDecimals);
    }
    if (whole.replaceFirst(RegExp(r'^0+'), '').length > 9) {
      return const ParseResult.fail(InputError.tooLarge);
    }

    final units = whole.isEmpty ? 0 : int.parse(whole);
    final thousandths = fractionDigits.isEmpty
        ? 0
        : int.parse(fractionDigits.padRight(AppConstants.quantityDecimals, '0'));
    final value = units * _milli + thousandths;

    if (value > max) return const ParseResult.fail(InputError.tooLarge);
    if (!allowZero && value == 0) {
      return const ParseResult.fail(InputError.notPositive);
    }
    return ParseResult.ok(value);
  }

  static String _number(int milli) {
    final whole = _grouping.format(milli ~/ _milli);
    final fraction = _fraction(milli % _milli);
    return fraction.isEmpty ? whole : '$whole.$fraction';
  }

  /// 250 -> "25", 5 -> "005", 0 -> "".
  static String _fraction(int thousandths) {
    if (thousandths == 0) return '';
    return thousandths
        .toString()
        .padLeft(AppConstants.quantityDecimals, '0')
        .replaceFirst(RegExp(r'0+$'), '');
  }
}
