import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

/// Wallet balance = initial balance + income − expenses + incoming transfers −
/// outgoing transfer − active savings deposit.
///
/// This query now combines four aggregates via `GROUP BY` + `LEFT
/// JOIN`. This test ensures that the replacement does not silently disappear
/// one of the sources — an error here means an incorrect money figure.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late TransactionRepository transaction;
  late GoalRepository target;

  setUp(() {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    transaction = TransactionRepository(db);
    target = GoalRepository(db);
  });

  tearDown(() => db.close());

  Future<String> newWallet(String name, {int initialBalance = 0}) =>
      wallet.save(
        name: name,
        type: WalletType.cash,
        initialBalance: initialBalance,
        icon: 'wallet',
        color: 0xFF1E6B4E,
      );

  Future<String> category(String type) async {
    final row = await (db.select(
      db.categories,
    )..where((t) => t.type.equals(type))).get();
    return row.first.id;
  }

  Future<int> balance(String walletId) => db.balanceWallet(walletId);

  test('dompet tanpa transaksi memakai saldo awal', () async {
    final id = await newWallet('Tunai', initialBalance: 250000);
    expect(await balance(id), 250000);
  });

  test(
    'pemasukan dan pengeluaran dijumlahkan dengan tanda yang benar',
    () async {
      final id = await newWallet('Tunai', initialBalance: 100000);
      await transaction.save(
        type: TransactionType.income,
        amount: 50000,
        walletId: id,
        categoryId: await category(TransactionType.income),
        occurredAt: DateTime(2026, 3, 10),
      );
      await transaction.save(
        type: TransactionType.expense,
        amount: 30000,
        walletId: id,
        categoryId: await category(TransactionType.expense),
        occurredAt: DateTime(2026, 3, 11),
      );

      expect(await balance(id), 120000);
    },
  );

  test('transfer keluar dan masuk dihitung di kedua dompet', () async {
    final cash = await newWallet('Tunai', initialBalance: 200000);
    final jago = await newWallet('Jago', initialBalance: 50000);

    await transaction.saveTransfer(
      fromWalletId: cash,
      toWalletId: jago,
      amount: 75000,
      occurredAt: DateTime(2026, 3, 10),
    );

    expect(await balance(cash), 125000);
    expect(await balance(jago), 125000);
  });

  test(
    'setoran tabungan mengurangi dompet asal, penarikan mengembalikannya',
    () async {
      final id = await newWallet('Tunai', initialBalance: 500000);
      final goalId = await target.save(
        name: 'Liburan',
        targetAmount: 1000000,
        icon: 'savings',
        color: 0xFF1E6B4E,
      );

      await target.addFund(goalId: goalId, walletId: id, amount: 150000);
      expect(await balance(id), 350000);

      await target.withdrawFund(goalId: goalId, walletId: id, amount: 50000);
      expect(await balance(id), 400000);
    },
  );

  test('setoran tanpa dompet asal tidak mengubah saldo mana pun', () async {
    final id = await newWallet('Tunai', initialBalance: 100000);
    final goalId = await target.save(
      name: 'Liburan',
      targetAmount: 500000,
      icon: 'savings',
      color: 0xFF1E6B4E,
    );

    await target.addFund(goalId: goalId, amount: 75000);

    expect(await balance(id), 100000);
  });

  test('data terhapus lunak tidak ikut dihitung', () async {
    final id = await newWallet('Tunai', initialBalance: 100000);
    final tx = await transaction.save(
      type: TransactionType.expense,
      amount: 40000,
      walletId: id,
      categoryId: await category(TransactionType.expense),
      occurredAt: DateTime(2026, 3, 10),
    );
    await transaction.delete(tx);
    expect(await balance(id), 100000);

    final transfer = await transaction.saveTransfer(
      fromWalletId: id,
      toWalletId: await newWallet('Jago'),
      amount: 20000,
      occurredAt: DateTime(2026, 3, 11),
    );
    // Transfers don't have their own `hapus()`; mark deleted as such
    // delete feature is performed.
    await (db.update(db.transfers)..where((t) => t.id.equals(transfer))).write(
      const TransfersCompanion(deletedAt: Value(1)),
    );
    expect(await balance(id), 100000);
  });

  test(
    'dompet arsip tidak muncul, saldonya tidak bocor ke dompet lain',
    () async {
      final cash = await newWallet('Tunai', initialBalance: 100000);
      final previous = await newWallet('Lama', initialBalance: 900000);
      await (db.update(db.wallets)..where((w) => w.id.equals(previous))).write(
        const WalletsCompanion(archived: Value(true)),
      );

      final all = await db.watchBalanceAll().first;
      expect(all.map((s) => s.walletId), [cash]);
      expect(all.single.balance, 100000);
    },
  );

  test(
    'semua source digabung menghasilkan angka yang sama dengan hitungan manual',
    () async {
      final id = await newWallet('Campur', initialBalance: 1000000);
      final other = await newWallet('Lain', initialBalance: 0);
      final goalId = await target.save(
        name: 'Motor',
        targetAmount: 5000000,
        icon: 'savings',
        color: 0xFF1E6B4E,
      );

      await transaction.save(
        type: TransactionType.income,
        amount: 300000,
        walletId: id,
        categoryId: await category(TransactionType.income),
        occurredAt: DateTime(2026, 3, 1),
      );
      await transaction.save(
        type: TransactionType.expense,
        amount: 120000,
        walletId: id,
        categoryId: await category(TransactionType.expense),
        occurredAt: DateTime(2026, 3, 2),
      );
      await transaction.saveTransfer(
        fromWalletId: id,
        toWalletId: other,
        amount: 80000,
        occurredAt: DateTime(2026, 3, 3),
      );
      await transaction.saveTransfer(
        fromWalletId: other,
        toWalletId: id,
        amount: 25000,
        occurredAt: DateTime(2026, 3, 4),
      );
      await target.addFund(goalId: goalId, walletId: id, amount: 60000);

      // 1,000,000 + 300,000 − 120,000 − 80,000 + 25,000 − 60,000
      expect(await balance(id), 1065000);
      // 0 + 80,000 (incoming transfer) − 25,000 (outgoing transfer)
      expect(await balance(other), 55000);
    },
  );

  test('stream saldo ikut berubah saat transaksi ditambahkan', () async {
    final id = await newWallet('Tunai', initialBalance: 10000);
    final value = <int>[];
    final subscription = db.watchBalanceAll().listen(
      (row) => value.add(row.first.balance),
    );

    await transaction.save(
      type: TransactionType.expense,
      amount: 2500,
      walletId: id,
      categoryId: await category(TransactionType.expense),
      occurredAt: DateTime(2026, 3, 10),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await subscription.cancel();

    expect(value.first, 10000);
    expect(value.last, 7500);
  });
}
