import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/stream_providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:acisku/services/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Target funds recorded without a wallet should not change the wallet balance,
/// while funds taken from the wallet keep the cut.
void main() {
  late AppDatabase db;
  late GoalRepository target;
  late WalletRepository wallet;

  setUp(() {
    db = AppDatabase.memory();
    target = GoalRepository(db);
    wallet = WalletRepository(db);
  });

  tearDown(() => db.close());

  Future<String> walletBaru() => wallet.save(
    nama: 'Tunai',
    tipe: WalletType.cash,
    saldoAwal: 1000000,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> targetBaru({int nominal = 500000}) => target.save(
    nama: 'Liburan',
    targetNominal: nominal,
    ikon: 'flight',
    warna: 0xFF1E6B4E,
  );

  Future<int> collected(String goalId) async {
    final row = await target.watchProgress().first;
    return row.firstWhere((p) => p.goalId == goalId).collected;
  }

  test('dana tanpa dompet menambah progres tanpa mengubah saldo', () async {
    final walletId = await walletBaru();
    final goalId = await targetBaru();
    final saldoAwal = await db.balanceWallet(walletId);

    await target.addFund(goalId: goalId, nominal: 150000);

    expect(await collected(goalId), 150000);
    expect(
      await db.balanceWallet(walletId),
      saldoAwal,
      reason: 'tanpa dompet berarti tidak ada saldo yang dipotong',
    );
  });

  test('dana dari dompet memotong saldo dompet', () async {
    final walletId = await walletBaru();
    final goalId = await targetBaru();
    final saldoAwal = await db.balanceWallet(walletId);

    await target.addFund(goalId: goalId, walletId: walletId, nominal: 200000);

    expect(await collected(goalId), 200000);
    expect(await db.balanceWallet(walletId), saldoAwal - 200000);
  });

  test('dana awal saat membuat target langsung tercatat', () async {
    final goalId = await targetBaru();

    await target.addFund(goalId: goalId, nominal: 50000);

    expect(await collected(goalId), 50000);
    final contribution = await db.select(db.savingContributions).get();
    expect(contribution.single.walletId, isNull);
  });

  test('dana target ikut dihitung ke Total Saldo seperti dompet', () async {
    final walletId = await walletBaru();
    final goalId = await targetBaru();

    await target.addFund(goalId: goalId, walletId: walletId, nominal: 200000);

    final progress = await target.watchProgress().first;
    final components = composeComponentsBalance(
      await db.watchBalanceAll().first,
      progress,
    );

    expect(progress.single.nama, 'Liburan');
    expect(progress.single.collected, 200000);
    expect(await db.balanceWallet(walletId), 800000);
    expect(totalComponentsBalance(components), 1000000);
    expect(
      balanceSummaryText(components),
      'Tunai: Rp800.000\nLiburan: Rp200.000\nTotal: Rp1.000.000',
    );

    final withoutTarget = composeComponentsBalance(
      await db.watchBalanceAll().first,
      progress,
      includeTargets: false,
    );
    expect(totalComponentsBalance(withoutTarget), 800000);
    expect(balanceSummaryText(withoutTarget), isNot(contains('Liburan')));
  });

  test('tarik, setel, dan hapus target menjaga Total Saldo', () async {
    final walletId = await walletBaru();
    final goalId = await targetBaru();

    await target.addFund(goalId: goalId, walletId: walletId, nominal: 300000);
    await target.withdrawFund(
      goalId: goalId,
      walletId: walletId,
      nominal: 100000,
    );
    expect(await db.balanceWallet(walletId), 800000);

    await target.adjustBalance(goalId: goalId, balanceBaru: 350000);
    var components = composeComponentsBalance(
      await db.watchBalanceAll().first,
      await target.watchProgress().first,
    );
    expect(totalComponentsBalance(components), 1150000);

    await target.delete(goalId);
    components = composeComponentsBalance(
      await db.watchBalanceAll().first,
      await target.watchProgress().first,
    );
    expect(await db.balanceWallet(walletId), 1000000);
    expect(totalComponentsBalance(components), 1000000);
  });

  test('progres dirujuk lewat id target, bukan nominal', () async {
    // Two targets with the same nominal value still have their own progress.
    final a = await targetBaru(nominal: 300000);
    final b = await targetBaru(nominal: 300000);

    await target.addFund(goalId: a, nominal: 75000);

    expect(await collected(a), 75000);
    expect(await collected(b), 0);
  });
}
