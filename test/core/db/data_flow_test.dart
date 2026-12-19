import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Core data flow: wallet → transaction → balance → summary → search.
/// All tested on a real SQLite database (memory mode), not a clone.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late TransactionRepository transaction;

  setUp(() {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    transaction = TransactionRepository(db);
  });

  tearDown(() => db.close());

  Future<String> categoryFirst(String tipe) async {
    final row = await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(tipe))).get();
    return row.first.id;
  }

  test('transaksi mengubah saldo dompet dan ringkasan hari', () async {
    final walletId = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 500000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final categoryOutflow = await categoryFirst(TransactionType.expense);
    final categoryInflow = await categoryFirst(TransactionType.income);
    final now = DateTime.now();

    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 125000,
      walletId: walletId,
      categoryId: categoryOutflow,
      catatan: 'makan siang',
      terjadiPada: now,
    );
    await transaction.save(
      tipe: TransactionType.income,
      nominal: 50000,
      walletId: walletId,
      categoryId: categoryInflow,
      terjadiPada: now,
    );

    final balance = await db.watchBalanceAll().first;
    expect(balance.single.balance, 425000);

    final summary = await db.watchSummaryDay(now).first;
    expect(summary.inflow, 50000);
    expect(summary.outflow, 125000);
  });

  test('saldo awal saja sudah tercatat sebagai saldo dompet', () async {
    await wallet.save(
      nama: 'Tabungan',
      tipe: WalletType.bank,
      saldoAwal: 750000,
      ikon: 'savings',
      warna: 0xFF2A8462,
    );

    final balance = await db.watchBalanceAll().first;
    expect(balance.single.balance, 750000);
    expect(balance.single.nama, 'Tabungan');
  });

  test('pencarian menemukan transaksi lewat catatan', () async {
    final walletId = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 100000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final category = await categoryFirst(TransactionType.expense);

    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 20000,
      walletId: walletId,
      categoryId: category,
      catatan: 'kopi pagi',
      terjadiPada: DateTime.now(),
    );
    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 30000,
      walletId: walletId,
      categoryId: category,
      catatan: 'bensin',
      terjadiPada: DateTime.now(),
    );

    final results = await transaction.search(kata: 'kopi').first;
    expect(results.length, 1);
    expect(results.single.transaction.catatan, 'kopi pagi');
  });

  test('filter rentang nominal menyaring hasil pencarian', () async {
    final walletId = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final category = await categoryFirst(TransactionType.expense);

    for (final nominal in [15000, 150000, 1500000]) {
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: nominal,
        walletId: walletId,
        categoryId: category,
        terjadiPada: DateTime.now(),
      );
    }

    final results = await transaction
        .search(minNominal: 100000, maxNominal: 200000)
        .first;
    expect(results.length, 1);
    expect(results.single.transaction.nominal, 150000);
  });
}
