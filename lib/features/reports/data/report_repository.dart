import 'package:drift/drift.dart' show Variable;

import '../../../core/db/app_database.dart';
import '../domain/period.dart';
import '../domain/report.dart';

/// Report filters. `null` means all.
class FilterReport {
  const FilterReport({this.walletId, this.type, this.categoryIds = const []});

  final String? walletId;
  final String? type;
  final List<String> categoryIds;

  bool get empty => walletId == null && type == null && categoryIds.isEmpty;
}

/// Report aggregation.
///
/// Totals, per category, and largest expenses are calculated in SQL so that
/// thousands of rows do not need to be moved to Dart. Only trends are grouped
/// in Dart, because local daily grouping requires the device's time zone.
class ReportRepository {
  ReportRepository(this._db);

  final AppDatabase _db;

  Future<Report> compute({
    required RangePeriod range,
    FilterReport filter = const FilterReport(),
    DateTime? now,
  }) async {
    final total = await _total(range, filter);
    final previous = await _total(range.previous, filter);
    final perCategory = await _perCategory(range, filter);
    final biggest = await _biggest(range, filter);
    final trend = await _trend(range, filter, now ?? DateTime.now());

    return Report(
      income: total.inflow,
      expense: total.outflow,
      amountTransaction: total.amount,
      amountExpense: total.amountOutflow,
      amountDay: range.amountDay,
      expensePrevious: previous.outflow,
      perCategory: perCategory,
      biggest: biggest,
      trend: trend,
    );
  }

  ({String clause, List<Variable<Object>> value}) _filterOut(
    RangePeriod range,
    FilterReport filter,
  ) {
    final part = <String>[
      't.deleted_at IS NULL',
      // Balance adjustments are not cash flows: they change wallet balances, however
      // may not add income/expenses, categories, trends, or
      // period comparison.
      "t.source != 'adjustment'",
      't.occurred_at BETWEEN ? AND ?',
    ];
    final value = <Variable<Object>>[
      Variable.withInt(range.start.millisecondsSinceEpoch),
      Variable.withInt(range.end.millisecondsSinceEpoch),
    ];

    if (filter.type != null && filter.type!.isNotEmpty) {
      part.add('t.type = ?');
      value.add(Variable.withString(filter.type!));
    }
    if (filter.walletId != null && filter.walletId!.isNotEmpty) {
      part.add('t.wallet_id = ?');
      value.add(Variable.withString(filter.walletId!));
    }
    if (filter.categoryIds.isNotEmpty) {
      final slot = List.filled(filter.categoryIds.length, '?').join(', ');
      part.add('t.category_id IN ($slot)');
      for (final id in filter.categoryIds) {
        value.add(Variable.withString(id));
      }
    }

    return (clause: part.join(' AND '), value: value);
  }

  Future<({int inflow, int outflow, int amount, int amountOutflow})> _total(
    RangePeriod range,
    FilterReport filter,
  ) async {
    final filterOut = _filterOut(range, filter);
    final row = await _db
        .customSelect(
          '''
SELECT
  COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount ELSE 0 END), 0) AS inflow,
  COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount ELSE 0 END), 0) AS outflow,
  COUNT(*) AS transaction_count,
  COALESCE(SUM(CASE WHEN t.type = 'expense' THEN 1 ELSE 0 END), 0) AS outflow_count
FROM transactions t
WHERE ${filterOut.clause}
''',
          variables: filterOut.value,
          readsFrom: {_db.transactions},
        )
        .getSingle();

    return (
      inflow: row.read<int>('inflow'),
      outflow: row.read<int>('outflow'),
      amount: row.read<int>('transaction_count'),
      amountOutflow: row.read<int>('outflow_count'),
    );
  }

  Future<List<RowCategory>> _perCategory(
    RangePeriod range,
    FilterReport filter,
  ) async {
    final filterOut = _filterOut(range, filter);
    final row = await _db
        .customSelect(
          '''
SELECT c.name AS name, c.color AS color, SUM(t.amount) AS total
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE ${filterOut.clause} AND t.type = 'expense'
GROUP BY c.id
ORDER BY total DESC
''',
          variables: filterOut.value,
          readsFrom: {_db.transactions, _db.categories},
        )
        .get();

    return [
      for (final b in row)
        RowCategory(
          name: b.read<String>('name'),
          total: b.read<int>('total'),
          color: b.read<int>('color'),
        ),
    ];
  }

  Future<List<RowBiggest>> _biggest(
    RangePeriod range,
    FilterReport filter,
  ) async {
    final filterOut = _filterOut(range, filter);
    final row = await _db
        .customSelect(
          '''
SELECT t.id AS id, c.name AS category, t.amount AS amount,
       t.occurred_at AS time
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE ${filterOut.clause} AND t.type = 'expense'
ORDER BY t.amount DESC
LIMIT 5
''',
          variables: filterOut.value,
          readsFrom: {_db.transactions, _db.categories},
        )
        .get();

    return [
      for (final b in row)
        RowBiggest(
          transactionId: b.read<String>('id'),
          category: b.read<String>('category'),
          amount: b.read<int>('amount'),
          time: DateTime.fromMillisecondsSinceEpoch(b.read<int>('time')),
        ),
    ];
  }

  /// Trend points per day (or per month for long ranges).
  ///
  /// Grouping is done by SQL, not Dart. The previous version moved
  /// each transaction row in that range to memory only to be summed
  /// per day — a year contains thousands of rows for a maximum output of 366 dots.
  ///
  /// The day limit uses SQLite's `'localtime'`, which reads the time zone
  /// device: transaction at 23.59 must be entered that day, not the day
  /// next according to UTC.
  Future<List<PointTrend>> _trend(
    RangePeriod range,
    FilterReport filter,
    DateTime now,
  ) async {
    final filterOut = _filterOut(range, filter);
    final row = await _db
        .customSelect(
          '''
SELECT
  strftime('%Y-%m-%d', t.occurred_at / 1000, 'unixepoch', 'localtime') AS day,
  strftime('%Y-%m', t.occurred_at / 1000, 'unixepoch', 'localtime') AS month,
  COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount ELSE 0 END), 0) AS inflow,
  COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount ELSE 0 END), 0) AS outflow
FROM transactions t
WHERE ${filterOut.clause}
GROUP BY day, month
ORDER BY day ASC
''',
          variables: filterOut.value,
          readsFrom: {_db.transactions},
        )
        .get();

    final monthly = range.amountDay > 31;
    final inflow = <DateTime, int>{};
    final outflow = <DateTime, int>{};

    for (final b in row) {
      final key = _keyTrend(
        b.read<String>(monthly ? 'month' : 'day'),
        monthly: monthly,
      );
      if (key == null) continue;
      inflow[key] = (inflow[key] ?? 0) + b.read<int>('inflow');
      outflow[key] = (outflow[key] ?? 0) + b.read<int>('outflow');
    }

    final key = {...inflow.keys, ...outflow.keys}.toList()..sort();

    return [
      for (final k in key)
        PointTrend(
          date: k,
          inflow: inflow[k] ?? 0,
          outflow: outflow[k] ?? 0,
          monthly: monthly,
        ),
    ];
  }

  /// `2026-11-08` or `2026-11` becomes local `DateTime`.
  ///
  /// `null` if the form is not recognized: unreadable lines are not
  /// may cancel the entire report.
  static DateTime? _keyTrend(String text, {required bool monthly}) {
    final part = text.split('-');
    if (part.length < 2) return null;
    final year = int.tryParse(part[0]);
    final month = int.tryParse(part[1]);
    if (year == null || month == null) return null;
    if (monthly) return DateTime(year, month);
    if (part.length != 3) return null;
    final day = int.tryParse(part[2]);
    if (day == null) return null;
    return DateTime(year, month, day);
  }
}
