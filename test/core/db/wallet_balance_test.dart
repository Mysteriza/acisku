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

  Future<String> walletBaru(String nama, {int saldoAwal = 0}) => wallet.save(
    nama: nama,
    tipe: WalletType.cash,
    saldoAwal: saldoAwal,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> category(String tipe) async {
    final row = await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(tipe))).get();
    return row.first.id;
  }

  Future<int> balance(String walletId) => db.balanceWallet(walletId);

  test('dompet tanpa transaksi memakai saldo awal', () async {
    final id = await walletBaru('Tunai', saldoAwal: 250000);
    expect(await balance(id), 250000);
  });

  test(
    'pemasukan dan pengeluaran dijumlahkan dengan tanda yang benar',
    () async {
      final id = await walletBaru('Tunai', saldoAwal: 100000);
      await transaction.save(
        tipe: TransactionType.income,
        nominal: 50000,
        walletId: id,
        categoryId: await category(TransactionType.income),
        terjadiPada: DateTime(2026, 3, 10),
      );
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 30000,
        walletId: id,
        categoryId: await category(TransactionType.expense),
        terjadiPada: DateTime(2026, 3, 11),
      );

      expect(await balance(id), 120000);
    },
  );

  test('transfer keluar dan masuk dihitung di kedua dompet', () async {
    final cash = await walletBaru('Tunai', saldoAwal: 200000);
    final jago = await walletBaru('Jago', saldoAwal: 50000);

    await transaction.saveTransfer(
      dariWalletId: cash,
      keWalletId: jago,
      nominal: 75000,
      terjadiPada: DateTime(2026, 3, 10),
    );

    expect(await balance(cash), 125000);
    expect(await balance(jago), 125000);
  });

  test(
    'setoran tabungan mengurangi dompet asal, penarikan mengembalikannya',
    () async {
      final id = await walletBaru('Tunai', saldoAwal: 500000);
      final goalId = await target.save(
        nama: 'Liburan',
        targetNominal: 1000000,
        ikon: 'savings',
        warna: 0xFF1E6B4E,
      );

      await target.addFund(goalId: goalId, walletId: id, nominal: 150000);
      expect(await balance(id), 350000);

      await target.withdrawFund(goalId: goalId, walletId: id, nominal: 50000);
      expect(await balance(id), 400000);
    },
  );

  test('setoran tanpa dompet asal tidak mengubah saldo mana pun', () async {
    final id = await walletBaru('Tunai', saldoAwal: 100000);
    final goalId = await target.save(
      nama: 'Liburan',
      targetNominal: 500000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    await target.addFund(goalId: goalId, nominal: 75000);

    expect(await balance(id), 100000);
  });

  test('data terhapus lunak tidak ikut dihitung', () async {
    final id = await walletBaru('Tunai', saldoAwal: 100000);
    final tx = await transaction.save(
      tipe: TransactionType.expense,
      nominal: 40000,
      walletId: id,
      categoryId: await category(TransactionType.expense),
      terjadiPada: DateTime(2026, 3, 10),
    );
    await transaction.delete(tx);
    expect(await balance(id), 100000);

    final transfer = await transaction.saveTransfer(
      dariWalletId: id,
      keWalletId: await walletBaru('Jago'),
      nominal: 20000,
      terjadiPada: DateTime(2026, 3, 11),
    );
    // Transfers don't have their own `hapus()`; mark deleted as such
    // delete feature is performed.
    await (db.update(db.transfers)..where((t) => t.id.equals(transfer))).write(
      const TransfersCompanion(dihapusPada: Value(1)),
    );
    expect(await balance(id), 100000);
  });

  test(
    'dompet arsip tidak muncul, saldonya tidak bocor ke dompet lain',
    () async {
      final cash = await walletBaru('Tunai', saldoAwal: 100000);
      final lama = await walletBaru('Lama', saldoAwal: 900000);
      await (db.update(db.wallets)..where((w) => w.id.equals(lama))).write(
        const WalletsCompanion(diarsipkan: Value(true)),
      );

      final all = await db.watchBalanceAll().first;
      expect(all.map((s) => s.walletId), [cash]);
      expect(all.single.balance, 100000);
    },
  );

  test(
    'semua sumber digabung menghasilkan angka yang sama dengan hitungan manual',
    () async {
      final id = await walletBaru('Campur', saldoAwal: 1000000);
      final other = await walletBaru('Lain', saldoAwal: 0);
      final goalId = await target.save(
        nama: 'Motor',
        targetNominal: 5000000,
        ikon: 'savings',
        warna: 0xFF1E6B4E,
      );

      await transaction.save(
        tipe: TransactionType.income,
        nominal: 300000,
        walletId: id,
        categoryId: await category(TransactionType.income),
        terjadiPada: DateTime(2026, 3, 1),
      );
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 120000,
        walletId: id,
        categoryId: await category(TransactionType.expense),
        terjadiPada: DateTime(2026, 3, 2),
      );
      await transaction.saveTransfer(
        dariWalletId: id,
        keWalletId: other,
        nominal: 80000,
        terjadiPada: DateTime(2026, 3, 3),
      );
      await transaction.saveTransfer(
        dariWalletId: other,
        keWalletId: id,
        nominal: 25000,
        terjadiPada: DateTime(2026, 3, 4),
      );
      await target.addFund(goalId: goalId, walletId: id, nominal: 60000);

      // 1,000,000 + 300,000 − 120,000 − 80,000 + 25,000 − 60,000
      expect(await balance(id), 1065000);
      // 0 + 80,000 (incoming transfer) − 25,000 (outgoing transfer)
      expect(await balance(other), 55000);
    },
  );

  test('stream saldo ikut berubah saat transaksi ditambahkan', () async {
    final id = await walletBaru('Tunai', saldoAwal: 10000);
    final nilai = <int>[];
    final subscription = db.watchBalanceAll().listen(
      (row) => nilai.add(row.first.balance),
    );

    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 2500,
      walletId: id,
      categoryId: await category(TransactionType.expense),
      terjadiPada: DateTime(2026, 3, 10),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await subscription.cancel();

    expect(nilai.first, 10000);
    expect(nilai.last, 7500);
  });
}
