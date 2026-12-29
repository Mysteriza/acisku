import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

/// Expenses may be paid from savings funds. Guarded invariants:
///
/// 1. Wallet balance **doesn't** change (the money was already out when deposited),
/// 2. savings funds decrease by the amount of expenditure,
/// 3. Expenditures must not exceed the remaining funds,
/// 4. exactly one source of funds per transaction — also maintained by `CHECK`.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late TransactionRepository transaction;
  late GoalRepository target;
  late String walletId;
  late String goalId;
  late String category;

  setUp(() async {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    transaction = TransactionRepository(db);
    target = GoalRepository(db);

    walletId = await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 500000,
      icon: 'wallet',
      color: 1,
    );
    goalId = await target.save(
      name: 'Liburan',
      targetAmount: 2000000,
      icon: 'savings',
      color: 1,
    );
    category =
        (await (db.select(db.categories)
                  ..where((c) => c.type.equals(TransactionType.expense))
                  ..limit(1))
                .getSingle())
            .id;
    // Savings funds 300,000, taken from wallet (balance becomes 200,000).
    await target.addFund(goalId: goalId, walletId: walletId, amount: 300000);
  });

  tearDown(() => db.close());

  Future<int> balanceWallet() => db.balanceWallet(walletId);

  Future<int> fundSavings() => transaction.fundSavings(goalId);

  Future<int> progressSavings() async {
    final list = await target.watchProgress().first;
    return list.firstWhere((p) => p.goalId == goalId).collected;
  }

  Future<String> shoppingFromSavings(int amount, {String? id}) {
    return transaction.save(
      id: id,
      type: TransactionType.expense,
      amount: amount,
      goalId: goalId,
      categoryId: category,
      occurredAt: DateTime(2026, 3, 10),
    );
  }

  test('pengeluaran dari tabungan tidak memotong saldo dompet', () async {
    final initialBalance = await balanceWallet();
    expect(initialBalance, 200000);

    await shoppingFromSavings(75000);

    expect(
      await balanceWallet(),
      initialBalance,
      reason: 'dompet tidak boleh ikut',
    );
    expect(await fundSavings(), 225000);
    expect(await progressSavings(), 225000);
  });

  test('pengeluaran dari dompet tidak menyentuh dana tabungan', () async {
    await transaction.save(
      type: TransactionType.expense,
      amount: 40000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime(2026, 3, 10),
    );

    expect(await balanceWallet(), 160000);
    expect(await fundSavings(), 300000);
  });

  test('dana tabungan tidak boleh minus', () async {
    await expectLater(
      shoppingFromSavings(300001),
      throwsA(
        isA<FundNotEnoughFailure>().having(
          (e) => e.message,
          'pesan',
          contains('300.000'),
        ),
      ),
    );
  });

  test('penolakan tidak menulis apa pun', () async {
    await expectLater(
      shoppingFromSavings(400000),
      throwsA(isA<FundNotEnoughFailure>()),
    );

    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await fundSavings(), 300000);
  });

  test('pas menghabiskan dana tabungan tetap boleh', () async {
    await shoppingFromSavings(300000);
    expect(await fundSavings(), 0);
    expect(await balanceWallet(), 200000);
  });

  test('amount boleh dinaikkan selama memakai sisa dana sendiri', () async {
    // 30,000 out of 300,000. Raising the same line to 250,000 should be allowed:
    // The 30,000 is his own, not someone else's use.
    final id = await shoppingFromSavings(30000);
    expect(await fundSavings(), 270000);

    await shoppingFromSavings(250000, id: id);

    expect(await fundSavings(), 50000);
    expect((await db.select(db.transactions).get()).length, 1);
  });

  test('menghapus transaksi mengembalikan dana tabungan', () async {
    final id = await shoppingFromSavings(100000);
    expect(await fundSavings(), 200000);

    await transaction.delete(id);

    expect(await fundSavings(), 300000);
    expect(await progressSavings(), 300000);
  });

  test('memindahkan source ke dompet mengembalikan dana tabungan', () async {
    final id = await shoppingFromSavings(100000);
    expect(await fundSavings(), 200000);

    await shoppingFromSavings(100000, id: id).catchError((_) => id);
    // Change the same line to wallet sourced.
    await transaction.save(
      id: id,
      type: TransactionType.expense,
      amount: 100000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime(2026, 3, 10),
    );

    expect(await fundSavings(), 300000, reason: 'tabungan tidak terpakai lagi');
    expect(await balanceWallet(), 100000);
  });

  test('pengeluaran dari tabungan memperbarui status tercapai', () async {
    final extraGoal = await target.save(
      name: 'Dana Darurat',
      targetAmount: 100000,
      icon: 'shield',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: extraGoal, amount: 100000);
    var row = await target.watchActive().first;
    expect(row.firstWhere((g) => g.id == extraGoal).achievedAt, isNotNull);

    final id = await transaction.save(
      type: TransactionType.expense,
      amount: 40000,
      goalId: extraGoal,
      categoryId: category,
      occurredAt: DateTime(2026, 3, 10),
    );
    row = await target.watchActive().first;
    expect(row.firstWhere((g) => g.id == extraGoal).achievedAt, isNull);

    await transaction.delete(id);
    row = await target.watchActive().first;
    expect(row.firstWhere((g) => g.id == extraGoal).achievedAt, isNotNull);
  });

  test('pemasukan tidak boleh bersumber tabungan', () async {
    await expectLater(
      transaction.save(
        type: TransactionType.income,
        amount: 10000,
        goalId: goalId,
        categoryId: category,
        occurredAt: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
  });

  test('dua source sekaligus ditolak', () async {
    await expectLater(
      transaction.save(
        type: TransactionType.expense,
        amount: 10000,
        walletId: walletId,
        goalId: goalId,
        categoryId: category,
        occurredAt: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
  });

  test('tanpa source dana ditolak', () async {
    await expectLater(
      transaction.save(
        type: TransactionType.expense,
        amount: 10000,
        categoryId: category,
        occurredAt: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
  });

  test('database menolak transaksi tanpa source dana', () async {
    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'x1',
              type: TransactionType.expense,
              amount: 1000,
              categoryId: category,
              occurredAt: 1,
              createdAt: 1,
              updatedAt: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('database menolak dua source sekaligus', () async {
    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'x2',
              type: TransactionType.expense,
              amount: 1000,
              walletId: Value(walletId),
              goalId: Value(goalId),
              categoryId: category,
              occurredAt: 1,
              createdAt: 1,
              updatedAt: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('baris transaksi membawa source tabungan, bukan dompet', () async {
    await shoppingFromSavings(50000);

    final row = await transaction.watchDay(DateTime(2026, 3, 10)).first;
    expect(row, hasLength(1));
    expect(row.single.wallet, isNull);
    expect(row.single.savings?.name, 'Liburan');
  });
}
