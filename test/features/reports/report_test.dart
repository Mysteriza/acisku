import 'package:acisku/features/reports/domain/period.dart';
import 'package:acisku/features/reports/domain/report.dart';
import 'package:flutter_test/flutter_test.dart';

Report _report({
  int income = 0,
  int expense = 0,
  int amountTransaction = 1,
  int amountExpense = 1,
  int amountDay = 30,
  int expensePrevious = 0,
}) {
  return Report(
    income: income,
    expense: expense,
    amountTransaction: amountTransaction,
    amountExpense: amountExpense,
    amountDay: amountDay,
    expensePrevious: expensePrevious,
    perCategory: const [],
    biggest: const [],
    trend: const [],
  );
}

void main() {
  group('tingkat tabungan', () {
    test('bagian pemasukan yang tidak terpakai dalam persen', () {
      final report = _report(income: 1500000, expense: 1000000);
      expect(report.rateSavings, 33);
    });

    test('null bila tidak ada pemasukan', () {
      final report = _report(income: 0, expense: 50000);
      expect(report.rateSavings, isNull);
    });

    test('negatif bila pengeluaran melebihi pemasukan', () {
      final report = _report(income: 100000, expense: 150000);
      expect(report.rateSavings, -50);
    });
  });

  group('rata-rata per transaksi', () {
    test('dibagi jumlah transaksi pengeluaran, bukan semua transaksi', () {
      final report = _report(
        expense: 90000,
        amountTransaction: 9,
        amountExpense: 3,
      );
      expect(report.averagePerTransaction, 30000);
    });

    test('null bila tidak ada pengeluaran', () {
      final report = _report(expense: 0, amountExpense: 0);
      expect(report.averagePerTransaction, isNull);
    });
  });

  group('rata-rata harian', () {
    test('memakai jumlah hari kalender, bukan hari yang ada transaksi', () {
      final report = _report(expense: 600000, amountDay: 30);
      expect(report.dailyAverage, 20000);
    });

    test('bulan 31 hari tetap membagi dengan 31', () {
      final report = _report(expense: 310000, amountDay: 31);
      expect(report.dailyAverage, 10000);
    });

    test('periode kosong tidak membagi nol', () {
      final report = _report(expense: 0, amountDay: 0);
      expect(report.dailyAverage, 0);
    });
  });

  group('perubahanPersen', () {
    test('null saat periode pembanding tidak punya pengeluaran', () {
      final report = _report(expense: 50000, expensePrevious: 0);
      expect(report.changePercent, isNull);
    });

    test('positif saat pengeluaran naik', () {
      final report = _report(expense: 150000, expensePrevious: 100000);
      expect(report.changePercent, 50);
    });

    test('negatif saat pengeluaran turun', () {
      final report = _report(expense: 50000, expensePrevious: 100000);
      expect(report.changePercent, -50);
    });
  });

  group('hitungRentang', () {
    final now = DateTime(2026, 10, 25, 14, 30);

    test('bulan ini dimulai tanggal 1 dan berakhir hari ini', () {
      final range = computeRange(PeriodReport.monthThis, now: now);
      expect(range.start, DateTime(2026, 10, 1));
      expect(range.end.day, 25);
    });

    test('7 hari berarti 7 hari kalender termasuk hari ini', () {
      final range = computeRange(PeriodReport.sevenDay, now: now);
      expect(range.amountDay, 7);
      expect(range.start, DateTime(2026, 10, 19));
    });

    test('bulan lalu memakai batas bulan sebelumnya', () {
      final range = computeRange(PeriodReport.monthLalu, now: now);
      expect(range.start, DateTime(2026, 9, 1));
      expect(range.end, DateTime(2026, 9, 30, 23, 59, 59, 999));
    });

    test('rentang sebelumnya sama panjang dan berakhir tepat sebelum awal', () {
      final range = computeRange(PeriodReport.monthThis, now: now);
      final lalu = range.previous;

      expect(lalu.amountDay, range.amountDay);
      expect(lalu.end.isBefore(range.start), isTrue);
      expect(range.start.difference(lalu.end), const Duration(milliseconds: 1));
    });

    test('rentang khusus memakai tanggal pilihan pengguna', () {
      final option = RangePeriod(
        start: DateTime(2026, 3, 10),
        end: DateTime(2026, 4, 2, 23, 59, 59, 999),
      );

      final range = computeRange(
        PeriodReport.special,
        now: now,
        special: option,
      );

      expect(range.start, option.start);
      expect(range.end, option.end);
      expect(range.amountDay, 24);
    });

    test('rentang khusus tanpa pilihan jatuh ke bulan berjalan', () {
      final range = computeRange(PeriodReport.special, now: now);

      expect(range.start, DateTime(2026, 10, 1));
      expect(range.end.day, 25);
    });
  });
}
