import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// The money should go back to its original wallet every time the note is cancelled, either
/// transaction records and savings target deposit records.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late CategoryRepository category;
  late TransactionRepository transaction;
  late GoalRepository target;

  setUp(() {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    category = CategoryRepository(db);
    transaction = TransactionRepository(db);
    target = GoalRepository(db);
  });

  tearDown(() => db.close());

  Future<String> walletBaru({int saldoAwal = 1000000}) => wallet.save(
    nama: 'Tunai',
    tipe: WalletType.cash,
    saldoAwal: saldoAwal,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> categoryExpense() async {
    final all = await category.watchAll().first;
    return all.firstWhere((k) => k.tipe == TransactionType.expense).id;
  }

  test('hapus transaksi mengembalikan uang ke dompet', () async {
    final walletId = await walletBaru();
    final categoryId = await categoryExpense();
    final time = DateTime(2026, 10, 26, 9);

    final id = await transaction.save(
      tipe: TransactionType.expense,
      nominal: 250000,
      walletId: walletId,
      categoryId: categoryId,
      terjadiPada: time,
    );
    expect(await db.balanceWallet(walletId), 750000);

    await transaction.delete(id);

    expect(
      await db.balanceWallet(walletId),
      1000000,
      reason: 'pengeluaran yang dibatalkan harus utuh kembali',
    );
  });

  test('hapus setoran mengembalikan uang ke dompet asal', () async {
    final walletId = await walletBaru();
    final goalId = await target.save(
      nama: 'Liburan',
      targetNominal: 5000000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.addFund(goalId: goalId, walletId: walletId, nominal: 300000);
    expect(await db.balanceWallet(walletId), 700000);

    final deposit = await db.select(db.savingContributions).get();
    await target.deleteDeposit(deposit.single.id);

    expect(await db.balanceWallet(walletId), 1000000);
    final progress = await target.watchProgress().first;
    expect(progress.single.collected, 0);
  });

  test('tarik dana mengembalikan uang ke dompet', () async {
    final walletId = await walletBaru();
    final goalId = await target.save(
      nama: 'Liburan',
      targetNominal: 5000000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.addFund(goalId: goalId, walletId: walletId, nominal: 400000);
    await target.withdrawFund(
      goalId: goalId,
      walletId: walletId,
      nominal: 150000,
    );

    expect(await db.balanceWallet(walletId), 750000);
    final progress = await target.watchProgress().first;
    expect(progress.single.collected, 250000);
  });

  test('setel saldo target tidak mengubah saldo dompet', () async {
    final walletId = await walletBaru();
    final goalId = await target.save(
      nama: 'Liburan',
      targetNominal: 5000000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.adjustBalance(goalId: goalId, balanceBaru: 900000);

    final progress = await target.watchProgress().first;
    expect(progress.single.collected, 900000);
    expect(
      await db.balanceWallet(walletId),
      1000000,
      reason: 'penyesuaian tanpa dompet tidak boleh memotong saldo',
    );
  });

  test('target tercapai dilepas lagi setelah dana ditarik', () async {
    final walletId = await walletBaru();
    final goalId = await target.save(
      nama: 'Liburan',
      targetNominal: 100000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.addFund(goalId: goalId, walletId: walletId, nominal: 100000);
    var goals = await db.select(db.savingGoals).get();
    expect(goals.single.tercapaiPada, isNotNull);

    await target.withdrawFund(
      goalId: goalId,
      walletId: walletId,
      nominal: 50000,
    );

    goals = await db.select(db.savingGoals).get();
    expect(
      goals.single.tercapaiPada,
      isNull,
      reason: 'penanda tercapai tidak boleh tertinggal setelah saldo turun',
    );
  });

  group('hapus target mengembalikan dana', () {
    Future<String> targetBaru() => target.save(
      nama: 'Motor Baru',
      targetNominal: 5000000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    test('dana kembali ke setiap dompet asal, tepat jumlahnya', () async {
      final cash = await walletBaru();
      final bankAccount = await wallet.save(
        nama: 'Bank Jago',
        tipe: WalletType.bank,
        saldoAwal: 500000,
        ikon: 'wallet',
        warna: 0xFF1E6B4E,
      );
      final goalId = await targetBaru();

      await target.addFund(goalId: goalId, walletId: cash, nominal: 250000);
      await target.addFund(
        goalId: goalId,
        walletId: bankAccount,
        nominal: 120000,
      );

      expect(await db.balanceWallet(cash), 750000);
      expect(await db.balanceWallet(bankAccount), 380000);

      await target.delete(goalId);

      expect(
        await db.balanceWallet(cash),
        1000000,
        reason: 'dana dari dompet Tunai harus utuh kembali',
      );
      expect(
        await db.balanceWallet(bankAccount),
        500000,
        reason: 'dana dari dompet Bank Jago harus utuh kembali',
      );
    });

    test('setoran tanpa asal dompet tidak menggeser dompet mana pun', () async {
      final cash = await walletBaru();
      final goalId = await targetBaru();

      await target.addFund(goalId: goalId, nominal: 200000);
      await target.addFund(goalId: goalId, walletId: cash, nominal: 100000);
      expect(await db.balanceWallet(cash), 900000);

      await target.delete(goalId);

      expect(
        await db.balanceWallet(cash),
        1000000,
        reason: 'dana tanpa asal dompet tidak boleh menambah saldo dompet',
      );
    });

    test('target dan setorannya hilang dari daftar sesudah dihapus', () async {
      final cash = await walletBaru();
      final goalId = await targetBaru();
      await target.addFund(goalId: goalId, walletId: cash, nominal: 100000);

      await target.delete(goalId);

      expect(await target.watchActive().first, isEmpty);
      expect(await target.watchHistory(goalId).first, isEmpty);
    });

    test(
      'danaKembaliPerDompet memperkirakan pengembalian per dompet',
      () async {
        final cash = await walletBaru();
        final bankAccount = await wallet.save(
          nama: 'Bank Jago',
          tipe: WalletType.bank,
          saldoAwal: 0,
          ikon: 'wallet',
          warna: 0xFF1E6B4E,
        );
        final goalId = await targetBaru();

        await target.addFund(goalId: goalId, walletId: cash, nominal: 70000);
        await target.addFund(
          goalId: goalId,
          walletId: bankAccount,
          nominal: 30000,
        );
        await target.addFund(goalId: goalId, nominal: 50000);

        final back = await target.fundBackPerWallet(goalId);

        expect(back, {cash: 70000, bankAccount: 30000});
        expect(
          back.values.fold<int>(0, (a, b) => a + b),
          100000,
          reason: 'dana tanpa asal dompet tidak ikut dihitung kembali',
        );
      },
    );
  });
}
