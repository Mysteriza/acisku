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

  Future<String> categoryFirst(String type) async {
    final row = await (db.select(
      db.categories,
    )..where((t) => t.type.equals(type))).get();
    return row.first.id;
  }

  test('transaksi mengubah saldo dompet dan ringkasan hari', () async {
    final walletId = await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 500000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final categoryOutflow = await categoryFirst(TransactionType.expense);
    final categoryInflow = await categoryFirst(TransactionType.income);
    final now = DateTime.now();

    await transaction.save(
      type: TransactionType.expense,
      amount: 125000,
      walletId: walletId,
      categoryId: categoryOutflow,
      note: 'makan siang',
      occurredAt: now,
    );
    await transaction.save(
      type: TransactionType.income,
      amount: 50000,
      walletId: walletId,
      categoryId: categoryInflow,
      occurredAt: now,
    );

    final balance = await db.watchBalanceAll().first;
    expect(balance.single.balance, 425000);

    final summary = await db.watchSummaryDay(now).first;
    expect(summary.inflow, 50000);
    expect(summary.outflow, 125000);
  });

  test('saldo awal saja sudah tercatat sebagai saldo dompet', () async {
    await wallet.save(
      name: 'Tabungan',
      type: WalletType.bank,
      initialBalance: 750000,
      icon: 'savings',
      color: 0xFF2A8462,
    );

    final balance = await db.watchBalanceAll().first;
    expect(balance.single.balance, 750000);
    expect(balance.single.name, 'Tabungan');
  });

  test('pencarian menemukan transaksi lewat note', () async {
    final walletId = await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final category = await categoryFirst(TransactionType.expense);

    await transaction.save(
      type: TransactionType.expense,
      amount: 20000,
      walletId: walletId,
      categoryId: category,
      note: 'kopi pagi',
      occurredAt: DateTime.now(),
    );
    await transaction.save(
      type: TransactionType.expense,
      amount: 30000,
      walletId: walletId,
      categoryId: category,
      note: 'bensin',
      occurredAt: DateTime.now(),
    );

    final results = await transaction.search(word: 'kopi').first;
    expect(results.length, 1);
    expect(results.single.transaction.note, 'kopi pagi');
  });

  test('filter rentang amount menyaring hasil pencarian', () async {
    final walletId = await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 1000000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final category = await categoryFirst(TransactionType.expense);

    for (final amount in [15000, 150000, 1500000]) {
      await transaction.save(
        type: TransactionType.expense,
        amount: amount,
        walletId: walletId,
        categoryId: category,
        occurredAt: DateTime.now(),
      );
    }

    final results = await transaction
        .search(minAmount: 100000, maxAmount: 200000)
        .first;
    expect(results.length, 1);
    expect(results.single.transaction.amount, 150000);
  });
}
