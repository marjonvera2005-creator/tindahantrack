/// Conversions between Dart values and SQLite column values.
abstract final class DbValues {
  /// DateTime -> epoch milliseconds (UTC).
  static int ms(DateTime value) => value.toUtc().millisecondsSinceEpoch;

  static int? msOrNull(DateTime? value) => value == null ? null : ms(value);

  /// Epoch milliseconds -> UTC DateTime.
  static DateTime date(Object? value) =>
      DateTime.fromMillisecondsSinceEpoch(value! as int, isUtc: true);

  static DateTime? dateOrNull(Object? value) =>
      value == null ? null : date(value);

  static int boolInt(bool value) => value ? 1 : 0;

  static bool intBool(Object? value) => value == 1;
}
