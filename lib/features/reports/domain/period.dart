import '../../../core/format/format.dart';

/// Selectable period on the Reports screen.
enum PeriodReport {
  dayThis,
  sevenDay,
  monthThis,
  monthLalu,
  tigaMonth,
  duaTwelveMonth,
  special,
}

extension LabelPeriod on PeriodReport {
  String get label => switch (this) {
    PeriodReport.dayThis => 'Hari ini',
    PeriodReport.sevenDay => '7 hari',
    PeriodReport.monthThis => 'Bulan ini',
    PeriodReport.monthLalu => 'Bulan lalu',
    PeriodReport.tigaMonth => '3 bulan',
    PeriodReport.duaTwelveMonth => '12 bulan',
    PeriodReport.special => 'Khusus',
  };
}

/// Inclusive date range with local day limits.
class RangePeriod {
  const RangePeriod({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  /// The number of calendar days, not the number of days that have transactions. Average
  /// Daily must also count empty days.
  int get amountDay => differenceDay(start, end) + 1;

  /// A range of this length that ends just before [beginning], is used for
  /// period comparison.
  RangePeriod get previous {
    final endLalu = start.subtract(const Duration(milliseconds: 1));
    final startLalu = startDay(endLalu).subtract(Duration(days: amountDay - 1));
    return RangePeriod(start: startLalu, end: endLalu);
  }
}

RangePeriod computeRange(
  PeriodReport period, {
  DateTime? now,
  RangePeriod? special,
}) {
  final current = now ?? DateTime.now();

  if (period == PeriodReport.special) {
    // Without user choice, the custom range falls to the current month in order
    // the screen does not go blank when the chip is selected first.
    return special ??
        RangePeriod(
          start: DateTime(current.year, current.month),
          end: endDay(current),
        );
  }

  return switch (period) {
    PeriodReport.dayThis => RangePeriod(
      start: startDay(current),
      end: endDay(current),
    ),
    PeriodReport.sevenDay => RangePeriod(
      start: startDay(current).subtract(const Duration(days: 6)),
      end: endDay(current),
    ),
    PeriodReport.monthThis => RangePeriod(
      start: DateTime(current.year, current.month),
      end: endDay(current),
    ),
    PeriodReport.monthLalu => RangePeriod(
      start: DateTime(current.year, current.month - 1),
      end: endDay(DateTime(current.year, current.month, 0)),
    ),
    PeriodReport.tigaMonth => RangePeriod(
      start: DateTime(current.year, current.month - 2),
      end: endDay(current),
    ),
    PeriodReport.duaTwelveMonth => RangePeriod(
      start: DateTime(current.year, current.month - 11),
      end: endDay(current),
    ),
    PeriodReport.special => RangePeriod(
      start: DateTime(current.year, current.month),
      end: endDay(current),
    ),
  };
}
