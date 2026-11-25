import 'date_formats.dart';

/// A half-open time range [start, end).
class TimeRange {
  const TimeRange(this.start, this.end);
  final DateTime start;
  final DateTime end;
}

abstract final class AppDates {
  /// Today on the phone's clock (Asia/Manila for the owner), midnight to
  /// midnight.
  static TimeRange today(DateTime now) {
    final local = now.toLocal();
    final start = DateTime(local.year, local.month, local.day);
    return TimeRange(start, DateTime(local.year, local.month, local.day + 1));
  }

  /// "Today, 2:14 PM", "Yesterday, 9:03 AM", or "Nov 25, 2026 · 2:14 PM".
  static String relative(DateTime value, DateTime now) {
    final v = value.toLocal();
    final today = AppDates.today(now);
    final time = AppDateFormats.time.format(v);
    if (!v.isBefore(today.start) && v.isBefore(today.end)) {
      return 'Today, $time';
    }
    final yesterdayStart = DateTime(
      today.start.year,
      today.start.month,
      today.start.day - 1,
    );
    if (!v.isBefore(yesterdayStart) && v.isBefore(today.start)) {
      return 'Yesterday, $time';
    }
    return AppDateFormats.dateTime(v);
  }
}
