import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/asset_transfer.dart';
import 'package:acisku/features/transactions/data/day_feed.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// All transfer directions must appear in the daily ledger as one movement
/// each: wallet-wallet, wallet-goal, goal-wallet, and paired goal-goal.
void main() {
  late AppDatabase db;
  final day = DateTime(2026, 12, 30, 10);

  setUp(() async {
    db = AppDatabase.memory();
    final wallets = WalletRepository(db);
    final a = await wallets.save(
      name: 'Dompet A',
      type: WalletType.cash,
      initialBalance: 1000000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final b = await wallets.save(
      name: 'Dompet B',
      type: WalletType.bank,
      initialBalance: 0,
      icon: 'account_balance',
      color: 0xFF3F6B7D,
    );
    final goals = GoalRepository(db);
    final g1 = await goals.save(
      name: 'Liburan',
      targetAmount: 1000000,
      icon: 'flight',
      color: 0xFF1E6B4E,
    );
    final g2 = await goals.save(
      name: 'Darurat',
      targetAmount: 2000000,
      icon: 'health_and_safety',
      color: 0xFF17513C,
    );
    final category = (await db.select(db.categories).get()).firstWhere(
      (k) => k.name == 'Makan & Minum' && k.type == TransactionType.expense,
    );
    final transfers = AssetTransferRepository(db);

    final wA = TransferAccountRef.wallet(a);
    final wB = TransferAccountRef.wallet(b);
    final goal1 = TransferAccountRef.savingGoal(g1);
    final goal2 = TransferAccountRef.savingGoal(g2);

    // 10:01 wallet -> wallet
    await transfers.transfer(
      from: wA,
      to: wB,
      amount: 100000,
      note: 'Pindah dompet',
      occurredAt: day.add(const Duration(minutes: 1)),
    );
    // 10:02 wallet -> goal
    await transfers.transfer(
      from: wA,
      to: goal1,
      amount: 50000,
      note: 'Nabung liburan',
      occurredAt: day.add(const Duration(minutes: 2)),
    );
    // 10:03 goal -> wallet
    await transfers.transfer(
      from: goal1,
      to: wB,
      amount: 20000,
      note: 'Tarik tunai',
      occurredAt: day.add(const Duration(minutes: 3)),
    );
    // 10:04 goal -> goal (written as two contribution rows)
    await transfers.transfer(
      from: goal1,
      to: goal2,
      amount: 10000,
      note: 'Pindah target',
      occurredAt: day.add(const Duration(minutes: 4)),
    );
    // 10:05 regular expense
    await TransactionRepository(db).save(
      type: TransactionType.expense,
      amount: 15000,
      walletId: a,
      categoryId: category.id,
      note: 'Kopi',
      occurredAt: day.add(const Duration(minutes: 5)),
    );
  });

  tearDown(() => db.close());

  test('semua arah pindah saldo muncul sekali di feed harian', () async {
    final feed = await DayFeedRepository(db).watchDay(day).first;

    expect(feed, hasLength(5));
    final transactions = feed.whereType<TransactionEntry>().toList();
    final transfers = feed.whereType<TransferEntry>().toList();
    expect(transactions, hasLength(1));
    expect(transactions.single.row.transaction.note, 'Kopi');
    expect(transfers, hasLength(4));

    final byAmount = {for (final t in transfers) t.amount: t};
    expect(byAmount.keys.toSet(), {100000, 50000, 20000, 10000});

    final walletWallet = byAmount[100000]!;
    expect(walletWallet.fromName, 'Dompet A');
    expect(walletWallet.toName, 'Dompet B');
    expect(walletWallet.note, 'Pindah dompet');

    final walletGoal = byAmount[50000]!;
    expect(walletGoal.fromName, 'Dompet A');
    expect(walletGoal.toName, 'Liburan');
    expect(walletGoal.note, 'Nabung liburan');

    final goalWallet = byAmount[20000]!;
    expect(goalWallet.fromName, 'Liburan');
    expect(goalWallet.toName, 'Dompet B');
    expect(goalWallet.note, 'Tarik tunai');

    final goalGoal = byAmount[10000]!;
    expect(goalGoal.fromName, 'Liburan');
    expect(goalGoal.toName, 'Darurat');
    expect(goalGoal.note, 'Pindah target');

    // Newest first: transaction 10:05 down to wallet transfer 10:01.
    expect(feed.first, isA<TransactionEntry>());
    expect(feed.last, isA<TransferEntry>());
    expect((feed.last as TransferEntry).amount, 100000);
  });
}
