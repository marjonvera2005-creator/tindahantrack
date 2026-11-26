import '../../core/constants/app_strings.dart';
import '../../core/utils/date_formats.dart';
import '../../core/utils/date_utils.dart';

enum SalesRangeKind { today, yesterday, week, month, custom }

/// A period of local days for Sales history: [start] <= time < [end].
class SalesRange {
  const SalesRange._(this.kind, this.start, this.end);

  final SalesRangeKind kind;
  final DateTime start;
  final DateTime end;

  static SalesRange of(SalesRangeKind kind, DateTime now) {
    final today = AppDates.today(now);
    final s = today.start;
    return switch (kind) {
      SalesRangeKind.today => SalesRange._(kind, s, today.end),
      SalesRangeKind.yesterday =>
        SalesRange._(kind, DateTime(s.year, s.month, s.day - 1), s),
      SalesRangeKind.week =>
        SalesRange._(kind, DateTime(s.year, s.month, s.day - 6), today.end),
      SalesRangeKind.month =>
        SalesRange._(kind, DateTime(s.year, s.month), today.end),
      SalesRangeKind.custom => SalesRange._(kind, s, today.end),
    };
  }

  /// From the first picked day to the end of the last picked day.
  static SalesRange custom(DateTime firstDay, DateTime lastDay) => SalesRange._(
    SalesRangeKind.custom,
    DateTime(firstDay.year, firstDay.month, firstDay.day),
    DateTime(lastDay.year, lastDay.month, lastDay.day + 1),
  );

  String get label => switch (kind) {
    SalesRangeKind.today => AppStrings.rangeToday,
    SalesRangeKind.yesterday => AppStrings.rangeYesterday,
    SalesRangeKind.week => AppStrings.rangeWeek,
    SalesRangeKind.month => AppStrings.rangeMonth,
    SalesRangeKind.custom => _customLabel(),
  };

  String _customLabel() {
    final last = DateTime(end.year, end.month, end.day - 1);
    final a = AppDateFormats.date.format(start);
    final b = AppDateFormats.date.format(last);
    return a == b ? a : '$a – $b';
  }

  static String kindLabel(SalesRangeKind kind) => switch (kind) {
    SalesRangeKind.today => AppStrings.rangeToday,
    SalesRangeKind.yesterday => AppStrings.rangeYesterday,
    SalesRangeKind.week => AppStrings.rangeWeek,
    SalesRangeKind.month => AppStrings.rangeMonth,
    SalesRangeKind.custom => AppStrings.rangeCustom,
  };
}
