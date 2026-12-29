import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/stream_providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/asset_transfer.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

/// One transfer repository handles every account pair and keeps the global
/// balance invariant: total wallets + savings never changes on a transfer.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late GoalRepository goal;
  late AssetTransferRepository transfer;
  late String cash;
  late String bank;
  late String holiday;
  late String laptop;

  setUp(() async {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    goal = GoalRepository(db);
    transfer = AssetTransferRepository(db);
    cash = await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 1000000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    bank = await wallet.save(
      name: 'Bank',
      type: WalletType.bank,
      initialBalance: 500000,
      icon: 'bank',
      color: 0xFF1E6B4E,
    );
    holiday = await goal.save(
      name: 'Liburan',
      targetAmount: 2000000,
      icon: 'flight',
      color: 0xFF1E6B4E,
    );
    laptop = await goal.save(
      name: 'Laptop',
      targetAmount: 10000000,
      icon: 'laptop',
      color: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<int> collected(String id) async {
    final rows = await goal.watchProgress().first;
    return rows.firstWhere((r) => r.goalId == id).collected;
  }

  Future<int> total() async {
    final components = composeComponentsBalance(
      await db.watchBalanceAll().first,
      await goal.watchProgress().first,
    );
    return totalComponentsBalance(components);
  }

  test('dompet ke dompet tidak mengubah Total Saldo', () async {
    await transfer.transfer(
      from: TransferAccountRef.wallet(cash),
      to: TransferAccountRef.wallet(bank),
      amount: 200000,
      occurredAt: DateTime(2026, 12, 29),
    );

    expect(await db.balanceWallet(cash), 800000);
    expect(await db.balanceWallet(bank), 700000);
    expect(await total(), 1500000);
    final rows = await db.select(db.transfers).get();
    expect(rows.single.amount, 200000);
  });

  test('dompet ke target menambah tabungan dan memotong dompet', () async {
    await transfer.transfer(
      from: TransferAccountRef.wallet(cash),
      to: TransferAccountRef.savingGoal(holiday),
      amount: 250000,
      note: 'Gaji',
      occurredAt: DateTime(2026, 12, 29),
    );

    expect(await collected(holiday), 250000);
    expect(await db.balanceWallet(cash), 750000);
    expect(await total(), 1500000);
    final contribution = await db.select(db.savingContributions).get();
    expect(contribution.single.walletId, cash);
    expect(contribution.single.note, 'Gaji');
  });

  test(
    'target ke dompet menarik dana dan mengembalikannya ke dompet',
    () async {
      await goal.addFund(goalId: holiday, walletId: cash, amount: 300000);

      await transfer.transfer(
        from: TransferAccountRef.savingGoal(holiday),
        to: TransferAccountRef.wallet(bank),
        amount: 100000,
        occurredAt: DateTime(2026, 12, 29),
      );

      expect(await collected(holiday), 200000);
      expect(await db.balanceWallet(cash), 700000);
      expect(await db.balanceWallet(bank), 600000);
      expect(await total(), 1500000);
    },
  );

  test('target ke target memakai pasangan kontribusi tanpa dompet', () async {
    await goal.addFund(goalId: holiday, amount: 300000);

    await transfer.transfer(
      from: TransferAccountRef.savingGoal(holiday),
      to: TransferAccountRef.savingGoal(laptop),
      amount: 120000,
      occurredAt: DateTime(2026, 12, 29),
    );

    expect(await collected(holiday), 180000);
    expect(await collected(laptop), 120000);
    expect(await db.balanceWallet(cash), 1000000);
    expect(await total(), 1800000);
  });

  test('transfer menolak dompet arsip dan dompet terhapus', () async {
    await (db.update(db.wallets)..where((t) => t.id.equals(bank))).write(
      const WalletsCompanion(archived: Value(true)),
    );
    await expectLater(
      transfer.transfer(
        from: TransferAccountRef.wallet(cash),
        to: TransferAccountRef.wallet(bank),
        amount: 1000,
        occurredAt: DateTime(2026, 12, 29),
      ),
      throwsA(isA<TransferFailure>()),
    );

    await (db.update(db.wallets)..where((t) => t.id.equals(cash))).write(
      WalletsCompanion(deletedAt: Value(1)),
    );
    await expectLater(
      transfer.transfer(
        from: TransferAccountRef.wallet(cash),
        to: TransferAccountRef.savingGoal(holiday),
        amount: 1000,
        occurredAt: DateTime(2026, 12, 29),
      ),
      throwsA(isA<TransferFailure>()),
    );
    expect(await db.select(db.transfers).get(), isEmpty);
  });

  test(
    'transfer gagal menolak akun sama, nominal salah, dan dana kurang',
    () async {
      await expectLater(
        transfer.transfer(
          from: TransferAccountRef.wallet(cash),
          to: TransferAccountRef.wallet(cash),
          amount: 10000,
          occurredAt: DateTime(2026, 12, 29),
        ),
        throwsA(isA<TransferFailure>()),
      );
      await expectLater(
        transfer.transfer(
          from: TransferAccountRef.wallet(cash),
          to: TransferAccountRef.wallet(bank),
          amount: 0,
          occurredAt: DateTime(2026, 12, 29),
        ),
        throwsA(isA<TransferFailure>()),
      );

      await goal.addFund(goalId: holiday, amount: 50000);
      await expectLater(
        transfer.transfer(
          from: TransferAccountRef.savingGoal(holiday),
          to: TransferAccountRef.savingGoal(laptop),
          amount: 60000,
          occurredAt: DateTime(2026, 12, 29),
        ),
        throwsA(isA<FundNotEnoughFailure>()),
      );

      expect(await collected(holiday), 50000);
      expect(await collected(laptop), 0);
      await expectLater(
        transfer.transfer(
          from: TransferAccountRef.wallet(cash),
          to: TransferAccountRef.savingGoal('tidak-ada'),
          amount: 1000,
          occurredAt: DateTime(2026, 12, 29),
        ),
        throwsA(isA<TransferFailure>()),
      );
    },
  );
}
