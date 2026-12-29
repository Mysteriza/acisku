/// Report filters. `null` means all.
class FilterReport {
  const FilterReport({this.walletId, this.type, this.categoryIds = const []});

  final String? walletId;
  final String? type;
  final List<String> categoryIds;

  bool get empty => walletId == null && type == null && categoryIds.isEmpty;
}

/// One spending slice per category.
class RowCategory {
  const RowCategory({
    required this.name,
    required this.total,
    required this.color,
  });

  final String name;
  final int total;
  final int color;
}

/// The largest spending transactions, enough to display and open.
class RowBiggest {
  const RowBiggest({
    required this.transactionId,
    required this.category,
    required this.amount,
    required this.time,
  });

  final String transactionId;
  final String category;
  final int amount;
  final DateTime time;
}

/// One point trend graph. [monthly] is true if the period is longer than
/// 31 days so the bars represent months.
class PointTrend {
  const PointTrend({
    required this.date,
    required this.inflow,
    required this.outflow,
    required this.monthly,
  });

  final DateTime date;
  final int inflow;
  final int outflow;
  final bool monthly;
}

/// Complete results of one report.
class Report {
  const Report({
    required this.income,
    required this.expense,
    required this.amountTransaction,
    required this.amountExpense,
    required this.amountDay,
    required this.expensePrevious,
    required this.perCategory,
    required this.biggest,
    required this.trend,
  });

  final int income;
  final int expense;
  final int amountTransaction;
  final int amountExpense;
  final int amountDay;
  final int expensePrevious;
  final List<RowCategory> perCategory;
  final List<RowBiggest> biggest;
  final List<PointTrend> trend;

  bool get empty => amountTransaction == 0;

  int get difference => income - expense;

  /// Average expenditure per calendar day in the period.
  int get dailyAverage => amountDay <= 0 ? 0 : (expense / amountDay).round();

  /// Unused portion of income, in percent.
  ///
  /// `null` if there is no income; negative numbers mean expenses
  /// exceeds income and remains displayed as is.
  int? get rateSavings {
    if (income <= 0) return null;
    return ((income - expense) / income * 100).round();
  }

  /// Average amount value of one expenditure transaction.
  ///
  /// `null` if there are no expenses, so that the UI does not display Rp0
  /// looks like zero division.
  int? get averagePerTransaction =>
      amountExpense == 0 ? null : (expense / amountExpense).round();

  /// Changes in expenditure compared to the previous period.
  ///
  /// `null` is used when the comparison period has no expenditure, so that
  /// The UI does not display zero division.
  int? get changePercent {
    if (expensePrevious == 0) return null;
    return ((expense - expensePrevious) / expensePrevious * 100).round();
  }
}
