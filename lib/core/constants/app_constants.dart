/// App-wide limits and fixed values.
///
/// The money and quantity limits keep `price * quantity` well inside a
/// 64-bit integer: 99,999,999,999 x 999,999,999 is about 1e20, which would
/// overflow, so prices are capped at ₱999,999.99 and quantities at 999,999.999.
/// The largest product is then about 1e17 (safe).
abstract final class AppConstants {
  static const String appName = 'TindahanTrack';
  static const String currencyCode = 'PHP';
  static const String currencySymbol = '₱';

  /// 1 peso = 100 centavos.
  static const int centavosPerPeso = 100;

  /// Quantities are stored in thousandths: 1 unit = 1000 milli-units.
  static const int milliPerUnit = 1000;

  /// Maximum decimal places for weight units (kg, g).
  static const int quantityDecimals = 3;

  /// Highest price per unit: ₱999,999.99.
  static const int maxPriceCentavos = 99999999;

  /// Highest amount for totals and cash received: ₱9,999,999.99.
  static const int maxAmountCentavos = 999999999;

  /// Highest quantity: 999,999.999 units.
  static const int maxQuantityMilli = 999999999;

  static const int productNameMax = 80;
  static const int categoryNameMax = 40;
  static const int storeNameMax = 60;
  static const int noteMax = 120;
}
