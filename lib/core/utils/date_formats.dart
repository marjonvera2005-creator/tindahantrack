import 'package:intl/intl.dart';

/// Date and time display formats.
///
/// No locale is passed on purpose: intl's built-in en_US data is always
/// available offline, while any other locale needs initializeDateFormatting()
/// first and throws otherwise.
abstract final class AppDateFormats {
  /// "2:14 PM"
  static final DateFormat time = DateFormat('h:mm a');

  /// "Nov 25, 2026"
  static final DateFormat date = DateFormat('MMM d, y');

  /// "Nov 25, 2026 · 2:14 PM"
  static String dateTime(DateTime value) =>
      '${date.format(value)} · ${time.format(value)}';
}
