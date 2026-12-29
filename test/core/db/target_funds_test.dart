import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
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

  Future<String> newWallet() => wallet.save(
    name: 'Tunai',
    type: WalletType.cash,
    initialBalance: 1000000,
    icon: 'wallet',
    color: 0xFF1E6B4E,
  );

  Future<String> newTarget({int amount = 500000}) => target.save(
    name: 'Liburan',
    targetAmount: amount,
    icon: 'flight',
    color: 0xFF1E6B4E,
  );

  Future<int> collected(String goalId) async {
    final row = await target.watchProgress().first;
    return row.firstWhere((p) => p.goalId == goalId).collected;
  }

  test('dana tanpa dompet menambah progres tanpa mengubah saldo', () async {
    final walletId = await newWallet();
    final goalId = await newTarget();
    final initialBalance = await db.balanceWallet(walletId);

    await target.addFund(goalId: goalId, amount: 150000);

    expect(await collected(goalId), 150000);
    expect(
      await db.balanceWallet(walletId),
      initialBalance,
      reason: 'tanpa dompet berarti tidak ada saldo yang dipotong',
    );
  });

  test('dana dari dompet memotong saldo dompet', () async {
    final walletId = await newWallet();
    final goalId = await newTarget();
    final initialBalance = await db.balanceWallet(walletId);

    await target.addFund(goalId: goalId, walletId: walletId, amount: 200000);

    expect(await collected(goalId), 200000);
    expect(await db.balanceWallet(walletId), initialBalance - 200000);
  });

  test('dana awal saat membuat target langsung tercatat', () async {
    final goalId = await newTarget();

    await target.addFund(goalId: goalId, amount: 50000);

    expect(await collected(goalId), 50000);
    final contribution = await db.select(db.savingContributions).get();
    expect(contribution.single.walletId, isNull);
  });

  test('dana target ikut dihitung ke Total Saldo seperti dompet', () async {
    final walletId = await newWallet();
    final goalId = await newTarget();

    await target.addFund(goalId: goalId, walletId: walletId, amount: 200000);

    final progress = await target.watchProgress().first;
    final components = composeComponentsBalance(
      await db.watchBalanceAll().first,
      progress,
    );

    expect(progress.single.name, 'Liburan');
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
    final walletId = await newWallet();
    final goalId = await newTarget();

    await target.addFund(goalId: goalId, walletId: walletId, amount: 300000);
    await target.withdrawFund(
      goalId: goalId,
      walletId: walletId,
      amount: 100000,
    );
    expect(await db.balanceWallet(walletId), 800000);

    await target.adjustBalance(goalId: goalId, newBalance: 350000);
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

  test(
    'transfer antar target memindahkan dana tanpa mengubah dompet',
    () async {
      final walletId = await newWallet();
      final from = await newTarget(amount: 500000);
      final to = await target.save(
        name: 'Motor Baru',
        targetAmount: 1000000,
        icon: 'directions_car',
        color: 0xFF1E6B4E,
      );
      await target.addFund(goalId: from, walletId: walletId, amount: 300000);

      await target.transferFund(fromGoalId: from, toGoalId: to, amount: 120000);

      expect(await collected(from), 180000);
      expect(await collected(to), 120000);
      expect(
        await db.balanceWallet(walletId),
        700000,
        reason: 'dana tetap di tabungan, dompet tidak ikut berubah',
      );
      final components = composeComponentsBalance(
        await db.watchBalanceAll().first,
        await target.watchProgress().first,
      );
      expect(totalComponentsBalance(components), 1000000);

      final fromHistory = await target.watchHistory(from).first;
      final toHistory = await target.watchHistory(to).first;
      expect(
        fromHistory.map((r) => r.deposit.amount),
        containsAll([-120000, 300000]),
      );
      expect(toHistory.single.deposit.amount, 120000);
      expect(toHistory.single.deposit.walletId, isNull);
      expect(toHistory.single.deposit.note, contains('Transfer dari'));
      expect(
        fromHistory.firstWhere((r) => r.deposit.amount < 0).deposit.note,
        contains('Transfer ke'),
      );
    },
  );

  test('transfer memperbarui status tercapai kedua target', () async {
    final from = await newTarget(amount: 100000);
    final to = await target.save(
      name: 'Motor Baru',
      targetAmount: 50000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: from, amount: 100000);

    var goals = await target.watchActive().first;
    expect(goals.firstWhere((g) => g.id == from).achievedAt, isNotNull);

    await target.transferFund(fromGoalId: from, toGoalId: to, amount: 60000);

    goals = await target.watchActive().first;
    expect(goals.firstWhere((g) => g.id == from).achievedAt, isNull);
    expect(goals.firstWhere((g) => g.id == to).achievedAt, isNotNull);
  });

  test('transfer ditolak bila dana sumber tidak cukup dan atomik', () async {
    final from = await newTarget(amount: 500000);
    final to = await target.save(
      name: 'Motor Baru',
      targetAmount: 1000000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: from, amount: 100000);

    await expectLater(
      target.transferFund(fromGoalId: from, toGoalId: to, amount: 100001),
      throwsA(isA<FundNotEnoughFailure>()),
    );

    expect(await collected(from), 100000);
    expect(await collected(to), 0);
    expect(await db.select(db.savingContributions).get(), hasLength(1));
  });

  test('transfer menolak target yang tidak ada atau sudah dihapus', () async {
    final from = await newTarget();
    final gone = await target.save(
      name: 'Motor Baru',
      targetAmount: 1000000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: from, amount: 100000);
    await target.delete(gone);

    await expectLater(
      target.transferFund(
        fromGoalId: from,
        toGoalId: 'tidak-ada',
        amount: 10000,
      ),
      throwsArgumentError,
    );
    await expectLater(
      target.transferFund(fromGoalId: from, toGoalId: gone, amount: 10000),
      throwsArgumentError,
    );

    expect(await collected(from), 100000);
    final active = await (db.select(
      db.savingContributions,
    )..where((t) => t.deletedAt.isNull())).get();
    expect(active.single.amount, 100000);
  });

  test('transfer menolak nominal nol dan target yang sama', () async {
    final from = await newTarget();
    final to = await target.save(
      name: 'Motor Baru',
      targetAmount: 1000000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );

    await expectLater(
      target.transferFund(fromGoalId: from, toGoalId: to, amount: 0),
      throwsArgumentError,
    );
    await expectLater(
      target.transferFund(fromGoalId: from, toGoalId: from, amount: 1000),
      throwsArgumentError,
    );
  });

  test('hapus salah satu catatan transfer membatalkan kedua sisi', () async {
    final walletId = await newWallet();
    final from = await newTarget(amount: 500000);
    final to = await target.save(
      name: 'Motor Baru',
      targetAmount: 50000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: from, walletId: walletId, amount: 300000);
    await target.transferFund(fromGoalId: from, toGoalId: to, amount: 40000);
    expect(await collected(from), 260000);
    expect(await collected(to), 40000);

    final outgoing = (await target.watchHistory(from).first).firstWhere(
      (r) => r.deposit.amount == -40000,
    );
    await target.deleteDeposit(outgoing.deposit.id);

    expect(await collected(from), 300000);
    expect(await collected(to), 0);
    expect(await db.balanceWallet(walletId), 700000);
    var goals = await target.watchActive().first;
    expect(goals.firstWhere((g) => g.id == to).achievedAt, isNull);

    final active = await (db.select(
      db.savingContributions,
    )..where((t) => t.deletedAt.isNull())).get();
    expect(active.map((c) => c.amount), containsAll([300000]));
    expect(active, hasLength(1));
  });

  test('hapus catatan transfer masuk juga menghapus sisi keluar', () async {
    final from = await newTarget(amount: 500000);
    final to = await target.save(
      name: 'Motor Baru',
      targetAmount: 500000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: from, amount: 100000);
    await target.transferFund(fromGoalId: from, toGoalId: to, amount: 25000);

    final incoming = (await target.watchHistory(to).first).single;
    await target.deleteDeposit(incoming.deposit.id);

    expect(await collected(from), 100000);
    expect(await collected(to), 0);
  });

  test(
    'tarik melebihi dana target ditolak dan tidak menulis apa pun',
    () async {
      final walletId = await newWallet();
      final goalId = await newTarget();
      await target.addFund(goalId: goalId, walletId: walletId, amount: 300000);

      await expectLater(
        target.withdrawFund(goalId: goalId, walletId: walletId, amount: 300001),
        throwsA(
          isA<FundNotEnoughFailure>().having(
            (e) => e.message,
            'pesan',
            contains('300.000'),
          ),
        ),
      );

      expect(await collected(goalId), 300000);
      expect(await db.balanceWallet(walletId), 700000);
      expect(await db.select(db.savingContributions).get(), hasLength(1));

      await target.withdrawFund(
        goalId: goalId,
        walletId: walletId,
        amount: 300000,
      );
      expect(await collected(goalId), 0);
      expect(await db.balanceWallet(walletId), 1000000);
    },
  );

  test('operasi dana target menolak nominal tidak valid', () async {
    final goalId = await newTarget();

    await expectLater(
      target.addFund(goalId: goalId, amount: 0),
      throwsArgumentError,
    );
    await expectLater(
      target.withdrawFund(goalId: goalId, amount: -10),
      throwsArgumentError,
    );
    await expectLater(
      target.adjustBalance(goalId: goalId, newBalance: -1),
      throwsArgumentError,
    );
    await expectLater(
      target.save(
        name: '   ',
        targetAmount: 100000,
        icon: 'savings',
        color: 0xFF1E6B4E,
      ),
      throwsArgumentError,
    );
    await expectLater(
      target.save(
        name: 'Nol',
        targetAmount: 0,
        icon: 'savings',
        color: 0xFF1E6B4E,
      ),
      throwsArgumentError,
    );
    expect(await collected(goalId), 0);
  });

  test(
    'hapus target sumber membatalkan transfer dan menjaga Total Saldo',
    () async {
      final walletId = await newWallet();
      final from = await newTarget(amount: 500000);
      final to = await target.save(
        name: 'Motor Baru',
        targetAmount: 1000000,
        icon: 'directions_car',
        color: 0xFF1E6B4E,
      );
      await target.addFund(goalId: from, walletId: walletId, amount: 300000);
      await target.transferFund(fromGoalId: from, toGoalId: to, amount: 40000);
      expect(await target.hasTransfers(from), isTrue);
      expect(await target.hasTransfers(to), isTrue);
      expect((await target.fundBackPerWallet(from))[walletId], 300000);

      await target.delete(from);

      final goals = await target.watchActive().first;
      expect(goals.map((g) => g.id), [to]);
      expect(await collected(to), 0);
      expect(await db.balanceWallet(walletId), 1000000);
      final components = composeComponentsBalance(
        await db.watchBalanceAll().first,
        await target.watchProgress().first,
      );
      expect(totalComponentsBalance(components), 1000000);
      expect(await target.hasTransfers(to), isFalse);
      expect(await target.hasTransfers(from), isFalse);
    },
  );

  test('hapus target tujuan mengembalikan dana ke target sumber', () async {
    final walletId = await newWallet();
    final from = await newTarget(amount: 500000);
    final to = await target.save(
      name: 'Motor Baru',
      targetAmount: 1000000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await target.addFund(goalId: from, walletId: walletId, amount: 300000);
    await target.transferFund(fromGoalId: from, toGoalId: to, amount: 40000);
    expect(await collected(from), 260000);
    expect(await collected(to), 40000);

    await target.delete(to);

    expect(await collected(from), 300000);
    expect(await db.balanceWallet(walletId), 700000);
    final components = composeComponentsBalance(
      await db.watchBalanceAll().first,
      await target.watchProgress().first,
    );
    expect(totalComponentsBalance(components), 1000000);
    final active = await (db.select(
      db.savingContributions,
    )..where((t) => t.deletedAt.isNull())).get();
    expect(active, hasLength(1));
    expect(active.single.amount, 300000);
  });

  test('progres dirujuk lewat id target, bukan amount', () async {
    // Two targets with the same amount value still have their own progress.
    final a = await newTarget(amount: 300000);
    final b = await newTarget(amount: 300000);

    await target.addFund(goalId: a, amount: 75000);

    expect(await collected(a), 75000);
    expect(await collected(b), 0);
  });
}
