import 'package:drift/drift.dart' show Variable;

import '../../../core/db/app_database.dart';
import '../domain/period.dart';
import '../domain/report.dart';

/// Report filters. `null` means all.
class FilterReport {
  const FilterReport({this.walletId, this.tipe, this.categoryIds = const []});

  final String? walletId;
  final String? tipe;
  final List<String> categoryIds;

  bool get empty => walletId == null && tipe == null && categoryIds.isEmpty;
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

  ({String clause, List<Variable<Object>> nilai}) _filterOut(
    RangePeriod range,
    FilterReport filter,
  ) {
    final part = <String>[
      't.dihapus_pada IS NULL',
      // Balance adjustments are not cash flows: they change wallet balances, however
      // may not add income/expenses, categories, trends, or
      // period comparison.
      "t.sumber != 'penyesuaian'",
      't.terjadi_pada BETWEEN ? AND ?',
    ];
    final nilai = <Variable<Object>>[
      Variable.withInt(range.start.millisecondsSinceEpoch),
      Variable.withInt(range.end.millisecondsSinceEpoch),
    ];

    if (filter.tipe != null && filter.tipe!.isNotEmpty) {
      part.add('t.tipe = ?');
      nilai.add(Variable.withString(filter.tipe!));
    }
    if (filter.walletId != null && filter.walletId!.isNotEmpty) {
      part.add('t.wallet_id = ?');
      nilai.add(Variable.withString(filter.walletId!));
    }
    if (filter.categoryIds.isNotEmpty) {
      final slot = List.filled(filter.categoryIds.length, '?').join(', ');
      part.add('t.category_id IN ($slot)');
      for (final id in filter.categoryIds) {
        nilai.add(Variable.withString(id));
      }
    }

    return (clause: part.join(' AND '), nilai: nilai);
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
  COALESCE(SUM(CASE WHEN t.tipe = 'pemasukan' THEN t.nominal ELSE 0 END), 0) AS masuk,
  COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN t.nominal ELSE 0 END), 0) AS keluar,
  COUNT(*) AS jumlah,
  COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN 1 ELSE 0 END), 0) AS jumlahKeluar
FROM transactions t
WHERE ${filterOut.clause}
''',
          variables: filterOut.nilai,
          readsFrom: {_db.transactions},
        )
        .getSingle();

    return (
      inflow: row.read<int>('masuk'),
      outflow: row.read<int>('keluar'),
      amount: row.read<int>('jumlah'),
      amountOutflow: row.read<int>('jumlahKeluar'),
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
SELECT c.nama AS nama, c.warna AS warna, SUM(t.nominal) AS total
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE ${filterOut.clause} AND t.tipe = 'pengeluaran'
GROUP BY c.id
ORDER BY total DESC
''',
          variables: filterOut.nilai,
          readsFrom: {_db.transactions, _db.categories},
        )
        .get();

    return [
      for (final b in row)
        RowCategory(
          nama: b.read<String>('nama'),
          total: b.read<int>('total'),
          warna: b.read<int>('warna'),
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
SELECT t.id AS id, c.nama AS kategori, t.nominal AS nominal,
       t.terjadi_pada AS waktu
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE ${filterOut.clause} AND t.tipe = 'pengeluaran'
ORDER BY t.nominal DESC
LIMIT 5
''',
          variables: filterOut.nilai,
          readsFrom: {_db.transactions, _db.categories},
        )
        .get();

    return [
      for (final b in row)
        RowBiggest(
          transactionId: b.read<String>('id'),
          category: b.read<String>('kategori'),
          nominal: b.read<int>('nominal'),
          time: DateTime.fromMillisecondsSinceEpoch(b.read<int>('waktu')),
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
  strftime('%Y-%m-%d', t.terjadi_pada / 1000, 'unixepoch', 'localtime') AS hari,
  strftime('%Y-%m', t.terjadi_pada / 1000, 'unixepoch', 'localtime') AS bulan,
  COALESCE(SUM(CASE WHEN t.tipe = 'pemasukan' THEN t.nominal ELSE 0 END), 0) AS masuk,
  COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN t.nominal ELSE 0 END), 0) AS keluar
FROM transactions t
WHERE ${filterOut.clause}
GROUP BY hari, bulan
ORDER BY hari ASC
''',
          variables: filterOut.nilai,
          readsFrom: {_db.transactions},
        )
        .get();

    final monthly = range.amountDay > 31;
    final inflow = <DateTime, int>{};
    final outflow = <DateTime, int>{};

    for (final b in row) {
      final kunci = _keyTrend(
        b.read<String>(monthly ? 'bulan' : 'hari'),
        monthly: monthly,
      );
      if (kunci == null) continue;
      inflow[kunci] = (inflow[kunci] ?? 0) + b.read<int>('masuk');
      outflow[kunci] = (outflow[kunci] ?? 0) + b.read<int>('keluar');
    }

    final kunci = {...inflow.keys, ...outflow.keys}.toList()..sort();

    return [
      for (final k in kunci)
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
