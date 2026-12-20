import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/seed.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/balance_adjustment.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

/// Setting the wallet balance should leave a trace: the difference is recorded as
/// adjustment transaction, and the balance calculated thereafter equals the figure
/// that the user types.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late AdjustmentBalance store;
  late String walletId;

  setUp(() async {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    store = AdjustmentBalance(db);
    walletId = await wallet.save(
      name: 'Jago',
      type: WalletType.bank,
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<int> balance() => db.balanceWallet(walletId);

  Future<List<Transaction>> allTransaction() => (db.select(
    db.transactions,
  )..where((t) => t.walletId.equals(walletId) & t.deletedAt.isNull())).get();

  Future<void> set(int newBalance) async {
    await store.save(
      id: walletId,
      name: 'Jago',
      type: WalletType.bank,
      balanceDestination: newBalance,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
  }

  test('saldo naik dicatat sebagai pemasukan bertanda plus', () async {
    await set(125000);

    expect(await balance(), 125000);

    final row = await allTransaction();
    expect(row, hasLength(1));
    expect(row.single.type, TransactionType.income);
    expect(row.single.amount, 25000);
    expect(row.single.note, 'dari Rp100.000');
    expect(row.single.source, TransactionSource.adjustment);
  });

  test(
    'penyesuaian tidak dihitung sebagai pemasukan atau pengeluaran',
    () async {
      await set(125000);

      final summary = await db.watchSummaryDay(DateTime.now()).first;
      expect(summary.inflow, 0);
      expect(summary.outflow, 0);
      expect(await balance(), 125000);
    },
  );

  test('saldo turun dicatat sebagai pengeluaran bertanda minus', () async {
    await set(60000);

    expect(await balance(), 60000);

    final row = await allTransaction();
    expect(row, hasLength(1));
    expect(row.single.type, TransactionType.expense);
    expect(row.single.amount, 40000);
    expect(row.single.note, 'dari Rp100.000');
  });

  test('saldo tidak berubah tidak membuat transaksi', () async {
    await set(100000);

    expect(await balance(), 100000);
    expect(await allTransaction(), isEmpty);
  });

  test('saldo awal tidak ikut digeser oleh penyesuaian', () async {
    // If the initial balance also shifts and transactions are also recorded, the balance will be
    // counted twice.
    await set(125000);
    expect((await wallet.search(walletId))!.initialBalance, 100000);
    expect(await balance(), 125000);

    await set(90000);
    expect((await wallet.search(walletId))!.initialBalance, 100000);
    expect(await balance(), 90000);

    // Two adjustments, two transactions, final balance as per last figure.
    final row = await allTransaction();
    expect(row, hasLength(2));
    // The note to each adjustment states the balance immediately before the adjustment,
    // not the initial wallet balance.
    final note = row.map((t) => t.note).toSet();
    expect(note, {'dari Rp100.000', 'dari Rp125.000'});
  });

  test('penyesuaian memakai kategori Update Saldo sesuai arah', () async {
    await set(150000);
    await set(100000);

    final category = {
      for (final k in await db.select(db.categories).get()) k.id: k,
    };
    final row = await allTransaction();
    expect(row, hasLength(2));
    for (final t in row) {
      final k = category[t.categoryId]!;
      expect(k.name, categoryUpdateBalance);
      expect(k.type, t.type, reason: 'kategori harus sejenis transaksinya');
    }
  });

  test('jatuh ke Lainnya bila Update Saldo dihapus pengguna', () async {
    // Default categories can be deleted; adjustments must still be recorded and
    // use another similar category, instead of secretly shifting the initial balance.
    await (db.delete(
      db.categories,
    )..where((t) => t.name.equals(categoryUpdateBalance))).go();

    await set(125000);

    expect(await balance(), 125000);
    final row = await allTransaction();
    expect(row, hasLength(1));
    final category = await (db.select(
      db.categories,
    )..where((t) => t.id.equals(row.single.categoryId))).getSingle();
    expect(category.name, 'Lainnya');
  });

  test('saldo tetap tepat walau ada transaksi lain sebelum disimpan', () async {
    // Real scenario: wallet sheet opened when balance is 100,000, user types
    // 120,000, then a bank notification records the expenditure of 5,000 before saving.
    // The difference should be calculated from the balance of 95,000, not from the existing 100,000
    // stale — otherwise the balance stops at 115,000.
    await TransactionRepository(db).save(
      type: TransactionType.expense,
      amount: 5000,
      walletId: walletId,
      categoryId:
          (await (db.select(db.categories)
                    ..where((c) => c.type.equals(TransactionType.expense))
                    ..limit(1))
                  .get())
              .single
              .id,
      occurredAt: DateTime(2026, 3, 10),
    );
    expect(await balance(), 95000);

    await set(120000);

    expect(await balance(), 120000, reason: 'harus tepat seperti yang diketik');
    final adjustment = (await allTransaction())
        .where((t) => t.note?.startsWith('dari ') ?? false)
        .toList();
    expect(adjustment, hasLength(1));
    expect(adjustment.single.amount, 25000);
    expect(adjustment.single.note, 'dari Rp95.000');
  });

  test('gagal di tengah tidak meninggalkan transaksi setengah jadi', () async {
    // A non-existent wallet ID creates a violation of the adjustment transaction insert
    // foreign key. Because the wallet and transaction are written in one transaction
    // database, there should be no remaining money rows.
    await expectLater(
      store.save(
        id: 'dompet-tidak-ada',
        name: 'Hantu',
        type: WalletType.bank,
        balanceDestination: 25000,
        icon: 'wallet',
        color: 0xFF1E6B4E,
      ),
      throwsA(anything),
    );

    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await db.select(db.wallets).get(), hasLength(1));
  });
}
