import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/reports/data/report_repository.dart';
import 'package:acisku/features/reports/domain/period.dart';
import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:flutter_test/flutter_test.dart';

/// Trends are calculated SQL, not by moving each row to Dart. Yang
/// tested here: fixed day limit using device time zone, and all
/// funding sources are also counted.
void main() {
  late AppDatabase db;
  late ReportRepository repo;

  setUp(() async {
    db = AppDatabase.memory();
    repo = ReportRepository(db);
    final cap = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            nama: 'Tunai',
            dibuatPada: cap,
            diubahPada: cap,
          ),
        );
    for (final (id, nama, tipe) in [
      ('k1', 'Makan', TransactionType.expense),
      ('k2', 'Gaji', TransactionType.income),
    ]) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: id,
              nama: nama,
              tipe: tipe,
              ikon: 'label',
              warna: 0xFF1E6B4E,
              dibuatPada: cap,
              diubahPada: cap,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  });

  tearDown(() => db.close());

  Future<void> record(int nominal, DateTime time, {bool inflow = false}) async {
    final cap = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 't${time.microsecondsSinceEpoch}$nominal',
            tipe: inflow ? TransactionType.income : TransactionType.expense,
            nominal: nominal,
            walletId: Value('w1'),
            categoryId: inflow ? 'k2' : 'k1',
            terjadiPada: time.millisecondsSinceEpoch,
            dibuatPada: cap,
            diubahPada: cap,
          ),
        );
  }

  test('transaksi pukul 23.59 dan 00.01 masuk hari yang berbeda', () async {
    final start = DateTime(2026, 3, 1);
    final end = DateTime(2026, 3, 31, 23, 59, 59, 999);
    await record(10000, DateTime(2026, 3, 10, 23, 59));
    await record(20000, DateTime(2026, 3, 11, 0, 1));

    final trend = await repo.compute(
      range: RangePeriod(start: start, end: end),
    );

    expect(trend.trend.length, 2, reason: 'dua hari lokal, bukan satu');
    expect(trend.trend[0].date, DateTime(2026, 3, 10));
    expect(trend.trend[0].outflow, 10000);
    expect(trend.trend[1].date, DateTime(2026, 3, 11));
    expect(trend.trend[1].outflow, 20000);
  });

  test('beberapa transaksi pada hari yang sama dijumlahkan', () async {
    await record(15000, DateTime(2026, 3, 10, 8));
    await record(25000, DateTime(2026, 3, 10, 19));
    await record(40000, DateTime(2026, 3, 10, 20), inflow: true);

    final trend = await repo.compute(
      range: RangePeriod(
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31, 23, 59, 59, 999),
      ),
    );

    expect(trend.trend.length, 1);
    expect(trend.trend.single.outflow, 40000);
    expect(trend.trend.single.inflow, 40000);
  });

  test('rentang panjang dikelompokkan per bulan', () async {
    await record(10000, DateTime(2026, 1, 5));
    await record(20000, DateTime(2026, 1, 25));
    await record(30000, DateTime(2026, 2, 8));

    final trend = await repo.compute(
      range: RangePeriod(
        start: DateTime(2026, 1, 1),
        end: DateTime(2026, 2, 28, 23, 59, 59, 999),
      ),
    );

    expect(trend.trend.length, 2);
    expect(trend.trend[0].monthly, isTrue);
    expect(trend.trend[0].date, DateTime(2026, 1));
    expect(trend.trend[0].outflow, 30000);
    expect(trend.trend[1].date, DateTime(2026, 2));
    expect(trend.trend[1].outflow, 30000);
  });

  test('transaksi terhapus tidak ikut dihitung', () async {
    await record(10000, DateTime(2026, 3, 10, 9));
    await db
        .update(db.transactions)
        .write(const TransactionsCompanion(dihapusPada: Value(1)));

    final trend = await repo.compute(
      range: RangePeriod(
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31, 23, 59, 59, 999),
      ),
    );

    expect(trend.trend, isEmpty);
  });
}
