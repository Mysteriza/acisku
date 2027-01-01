import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../core/providers.dart';
import '../features/goals/data/goal_repository.dart';
import '../features/transactions/data/day_feed.dart';
import '../features/transactions/data/transaction_repository.dart';
import 'stream/change_debouncer.dart';

/// Streams used across screens. Defined once so that all screens
/// look at the same data and don't make duplicate queries.

final balanceWalletProvider = StreamProvider<List<WalletBalance>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchBalanceAll();
});

/// One balance component is taken into account: active wallet or target funds.
typedef ComponentsBalance = ({String name, int balance});

/// Wallet and target are both money containers, so both are included in the Total Balance.
List<ComponentsBalance> composeComponentsBalance(
  List<WalletBalance> wallet,
  List<GoalProgress> progress, {
  bool includeTargets = true,
}) => [
  for (final d in wallet) (name: d.name, balance: d.balance),
  if (includeTargets)
    for (final p in progress) (name: p.name, balance: p.collected),
];

int totalComponentsBalance(List<ComponentsBalance> components) =>
    components.fold<int>(0, (amount, row) => amount + row.balance);

/// A screenshot on the screen that changes when the wallet or target changes.
final componentsBalanceProvider = Provider<List<ComponentsBalance>>((ref) {
  final wallet =
      ref.watch(balanceWalletProvider).value ?? const <WalletBalance>[];
  final progress =
      ref.watch(progressTargetProvider).value ?? const <GoalProgress>[];
  return composeComponentsBalance(
    wallet,
    progress,
    includeTargets: ref.watch(includeTargetsInTotalProvider),
  );
});

final totalBalanceProvider = Provider<int>(
  (ref) => totalComponentsBalance(ref.watch(componentsBalanceProvider)),
);

/// One-pass read paths for widgets, notifications, and assistants.
Future<List<ComponentsBalance>> readComponentsBalance(WidgetRef ref) async {
  final db = await ref.read(appDatabaseProvider.future);
  final wallet = await db.watchBalanceAll().first;
  final progress = await (await ref.read(goalRepositoryProvider.future))
      .watchProgress()
      .first;
  final repo = await ref.read(settingsRepositoryProvider.future);
  return composeComponentsBalance(
    wallet,
    progress,
    includeTargets: await repo.includeTargetsInTotal(),
  );
}

final summaryDayProvider =
    StreamProvider.family<({int inflow, int outflow}), DateTime>((
      ref,
      day,
    ) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.watchSummaryDay(day);
    });

final walletActiveProvider = StreamProvider<List<Wallet>>((ref) async* {
  final repo = await ref.watch(walletRepositoryProvider.future);
  yield* repo.watchActive();
});

final walletAllProvider = StreamProvider<List<Wallet>>((ref) async* {
  final repo = await ref.watch(walletRepositoryProvider.future);
  yield* repo.watchAll();
});

final categoryAllProvider = StreamProvider<List<Category>>((ref) async* {
  final repo = await ref.watch(categoryRepositoryProvider.future);
  yield* repo.watchAll();
});

final transactionDayProvider =
    StreamProvider.family<List<RowTransaction>, DateTime>((ref, day) async* {
      final repo = await ref.watch(transactionRepositoryProvider.future);
      yield* repo.watchDay(day);
    });

/// One day of transactions and account transfers, ready for Home and History.
final dayFeedProvider = StreamProvider.family<List<DayEntry>, DateTime>((
  ref,
  day,
) async* {
  final repo = await ref.watch(dayFeedRepositoryProvider.future);
  yield* repo.watchDay(day);
});

/// Notes that have been used, for quick filling and for studying
/// category.
///
/// The key is transaction type + category ID: Expenditure, Income, and records
/// Transfers are never mixed, and when a category has been selected the list
/// narrowed it down to that category so it stays short.
final noteHistoryProvider =
    StreamProvider.family<
      List<NoteHistory>,
      ({String type, String? categoryId})
    >((ref, key) async* {
      final repo = await ref.watch(transactionRepositoryProvider.future);
      yield* repo.watchNoteHistory(type: key.type, categoryId: key.categoryId);
    });

final targetProvider = StreamProvider<List<SavingsGoal>>((ref) async* {
  final repo = await ref.watch(goalRepositoryProvider.future);
  yield* repo.watchActive();
});

final progressTargetProvider = StreamProvider<List<GoalProgress>>((ref) async* {
  final repo = await ref.watch(goalRepositoryProvider.future);
  yield* repo.watchProgress();
});

/// Report data revision marker.
///
/// The Reports page crunches the numbers via multiple aggregate queries once
/// running, so without this marker the numbers that have appeared will not change
/// when there is a new transaction. The value itself is meaningless; which is used
/// just the fact that the value changes.
///
/// The change is delayed for a while: one save hits multiple tables,
/// and without delay the report is recalculated many times for one action.
final revisionReportProvider = StreamProvider<int>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* postponeChange(
    db.watchRevisionReport(),
    const Duration(milliseconds: 250),
  );
});

/// Deposit history of one target, newest first, as much as [limit] first line.
///
/// The limit also becomes a provider key so that every time the limit is increased
/// reading new queries; `null` value means the entire history (used by test).
final historyTargetProvider =
    StreamProvider.family<List<RowDeposit>, ({String goalId, int? limit})>((
      ref,
      key,
    ) async* {
      final repo = await ref.watch(goalRepositoryProvider.future);
      yield* repo.watchHistory(key.goalId, limit: key.limit);
    });

/// Cross-date transaction search used by the global search page.
final transactionSearchProvider = StreamProvider.autoDispose
    .family<List<RowTransaction>, ({String word, int limit})>((
      ref,
      key,
    ) async* {
      final repo = await ref.watch(transactionRepositoryProvider.future);
      yield* repo.search(word: key.word, limit: key.limit);
    });
