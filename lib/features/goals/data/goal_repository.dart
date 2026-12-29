import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';

/// Progress of one savings target, referred to via target ID.
typedef GoalProgress = ({
  String goalId,
  String name,
  int collected,
  int target,
});

/// One line of savings history: the deposit and the wallet it came from.
typedef RowDeposit = ({SavingsContribution deposit, String? walletName});

class GoalRepository {
  GoalRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<SavingsGoal>> watchActive() =>
      (_db.select(_db.savingGoals)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  Stream<List<GoalProgress>> watchProgress() {
    return _db
        .customSelect(
          '''
SELECT g.id AS goal_id,
       g.name AS name,
       COALESCE(c.total, 0) - COALESCE(p.total, 0) AS collected,
       g.target_amount AS target
FROM saving_goals g
LEFT JOIN (
  SELECT goal_id, SUM(amount) AS total
  FROM saving_contributions
  WHERE deleted_at IS NULL
  GROUP BY goal_id
) c ON c.goal_id = g.id
LEFT JOIN (
  SELECT goal_id, SUM(amount) AS total
  FROM transactions
  WHERE deleted_at IS NULL AND type = 'expense' AND goal_id IS NOT NULL
  GROUP BY goal_id
) p ON p.goal_id = g.id
WHERE g.deleted_at IS NULL
''',
          readsFrom: {
            _db.savingGoals,
            _db.savingContributions,
            _db.transactions,
          },
        )
        .watch()
        .map(
          (row) => row
              .map(
                (r) => (
                  goalId: r.read<String>('goal_id'),
                  name: r.read<String>('name'),
                  collected: r.read<int>('collected'),
                  target: r.read<int>('target'),
                ),
              )
              .toList(),
        );
  }

  /// A target's deposit history, most recent first, complete with wallet name.
  ///
  /// The wallet may be empty (deposit without deducting the balance), so you must join
  /// left outer — inner join will remove that row from history.
  ///
  /// [limit] truncates the number of lines read. The history of a target can
  /// contains thousands of daily deposits; without limit, the entire table goes into memory
  /// every time the history sheet is opened. The history sheet asks for it in stages.
  Stream<List<RowDeposit>> watchHistory(String goalId, {int? limit}) {
    final query =
        _db.select(_db.savingContributions).join([
            leftOuterJoin(
              _db.wallets,
              _db.wallets.id.equalsExp(_db.savingContributions.walletId),
            ),
          ])
          ..where(
            _db.savingContributions.deletedAt.isNull() &
                _db.savingContributions.goalId.equals(goalId),
          )
          ..orderBy([
            OrderingTerm.desc(_db.savingContributions.occurredAt),
            OrderingTerm.desc(_db.savingContributions.createdAt),
          ]);

    if (limit != null) query.limit(limit);

    return query.watch().map(
      (row) => row
          .map(
            (r) => (
              deposit: r.readTable(_db.savingContributions),
              walletName: r.readTableOrNull(_db.wallets)?.name,
            ),
          )
          .toList(),
    );
  }

  Future<String> save({
    String? id,
    required String name,
    required int targetAmount,
    DateTime? deadline,
    required String icon,
    required int color,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(
        name,
        'name',
        'Nama target tidak boleh kosong.',
      );
    }
    if (targetAmount <= 0) {
      throw ArgumentError.value(
        targetAmount,
        'targetAmount',
        'Nominal target harus lebih besar dari nol.',
      );
    }
    AppLog.instance.info(
      AppLogArea.action,
      'goal_saved',
      fields: {'operation': id == null ? 'create' : 'update'},
    );
    final now = DateTime.now().millisecondsSinceEpoch;

    if (id == null) {
      final fresh = _uuid.v4();
      await _db
          .into(_db.savingGoals)
          .insert(
            SavingGoalsCompanion.insert(
              id: fresh,
              name: cleanName,
              targetAmount: targetAmount,
              deadline: Value(deadline?.millisecondsSinceEpoch),
              icon: Value(icon),
              color: Value(color),
              createdAt: now,
              updatedAt: now,
            ),
          );
      return fresh;
    }

    await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
      SavingGoalsCompanion(
        name: Value(cleanName),
        targetAmount: Value(targetAmount),
        deadline: Value(deadline?.millisecondsSinceEpoch),
        icon: Value(icon),
        color: Value(color),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  /// Add funds to the target, then mark the target achieved if progress is made
  /// has met the target.
  ///
  /// [walletId] optional: if empty, funds are considered to be held outside
  /// any wallet (e.g. cash that has not been accounted for), so it doesn't exist
  /// reduced wallet balance.
  Future<void> addFund({
    required String goalId,
    String? walletId,
    required int amount,
    String? note,
    DateTime? occurredAt,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Nominal harus lebih dari 0.',
      );
    }
    AppLog.instance.info(AppLogArea.action, 'goal_fund_added');
    await _db.transaction(() async {
      await _requireActiveGoal(goalId);
      if (walletId != null) await _requireActiveWallet(walletId);
      final stamps = _timestamps(occurredAt);
      await _insertContribution(
        goalId: goalId,
        walletId: walletId,
        amount: amount,
        note: note,
        occurredAt: stamps.time,
        createdAt: stamps.now,
      );
      await _updateAchieved(goalId);
    });
  }

  /// Withdraw funds from the target and return them to the wallet.
  ///
  /// Deposits are kept as negative amount. Wallet balance is calculated from
  /// `- SUM(amount setoran)`, so negative numbers automatically increase the balance
  /// new tableless destination wallet.
  Future<void> withdrawFund({
    required String goalId,
    String? walletId,
    required int amount,
    String? note,
    DateTime? occurredAt,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Nominal harus lebih dari 0.',
      );
    }
    AppLog.instance.info(AppLogArea.action, 'goal_fund_withdrawn');
    await _db.transaction(() async {
      final goal = await _requireActiveGoal(goalId);
      if (walletId != null) await _requireActiveWallet(walletId);
      final collected = await _balanceCollected(goalId);
      if (amount > collected) {
        throw FundNotEnoughFailure(
          'Dana terkumpul di ${goal.name} hanya ${formatRupiah(collected)}. '
          'Tidak bisa menarik lebih dari itu.',
        );
      }
      final stamps = _timestamps(occurredAt);
      await _insertContribution(
        goalId: goalId,
        walletId: walletId,
        amount: -amount,
        note: note,
        occurredAt: stamps.time,
        createdAt: stamps.now,
      );
      await _updateAchieved(goalId);
    });
  }

  /// Move funds from one savings goal to another without touching any wallet.
  ///
  /// Both sides are written as contribution rows in one transaction: a negative
  /// deposit on the source and a positive deposit on the destination. Wallet
  /// balances therefore stay unchanged because the money never leaves savings.
  Future<void> transferFund({
    required String fromGoalId,
    required String toGoalId,
    required int amount,
    String? note,
    DateTime? occurredAt,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Nominal harus lebih dari 0.',
      );
    }
    if (fromGoalId == toGoalId) {
      throw ArgumentError('Target asal dan tujuan harus berbeda.');
    }
    AppLog.instance.info(AppLogArea.action, 'goal_fund_transferred');

    final stamps = _timestamps(occurredAt);

    await _db.transaction(() async {
      final from = await _requireActiveGoal(fromGoalId);
      final to = await _requireActiveGoal(toGoalId);
      final collected = await _balanceCollected(fromGoalId);
      if (collected < amount) {
        throw FundNotEnoughFailure(
          'Dana terkumpul di ${from.name} hanya ${formatRupiah(collected)}. '
          'Tidak bisa mentransfer lebih dari itu.',
        );
      }

      final noteText = note?.trim();
      await _insertContribution(
        goalId: fromGoalId,
        amount: -amount,
        note: noteText == null || noteText.isEmpty
            ? 'Transfer ke ${to.name}'
            : 'Transfer ke ${to.name} · $noteText',
        occurredAt: stamps.time,
        createdAt: stamps.now,
      );
      await _insertContribution(
        goalId: toGoalId,
        amount: amount,
        note: noteText == null || noteText.isEmpty
            ? 'Transfer dari ${from.name}'
            : 'Transfer dari ${from.name} · $noteText',
        occurredAt: stamps.time,
        createdAt: stamps.now,
      );
      await _updateAchieved(fromGoalId);
      await _updateAchieved(toGoalId);
    });
  }

  /// Set total savings to [newBalance].
  ///
  /// The difference is recorded as one adjustment line without wallet, so
  /// the balance of any wallet does not change.
  Future<void> adjustBalance({
    required String goalId,
    required int newBalance,
  }) async {
    if (newBalance < 0) {
      throw ArgumentError.value(
        newBalance,
        'newBalance',
        'Saldo target tidak boleh minus.',
      );
    }
    await _db.transaction(() async {
      await _requireActiveGoal(goalId);
      final difference = newBalance - await _balanceCollected(goalId);
      if (difference == 0) return;
      final stamps = _timestamps(null);
      await _insertContribution(
        goalId: goalId,
        amount: difference,
        note: 'Penyesuaian saldo',
        occurredAt: stamps.time,
        createdAt: stamps.now,
      );
      await _updateAchieved(goalId);
    });
  }

  Future<SavingsGoal> _requireActiveGoal(String goalId) async {
    final goal =
        await (_db.select(_db.savingGoals)
              ..where((t) => t.id.equals(goalId) & t.deletedAt.isNull()))
            .getSingleOrNull();
    if (goal == null) throw ArgumentError('Target tidak ditemukan.');
    return goal;
  }

  Future<void> _requireActiveWallet(String walletId) async {
    final wallet =
        await (_db.select(_db.wallets)
              ..where((t) => t.id.equals(walletId) & t.deletedAt.isNull()))
            .getSingleOrNull();
    if (wallet == null) throw ArgumentError('Dompet tidak ditemukan.');
  }

  ({int now, int time}) _timestamps(DateTime? occurredAt) {
    final current = DateTime.now();
    return (
      now: current.millisecondsSinceEpoch,
      time: (occurredAt ?? current).millisecondsSinceEpoch,
    );
  }

  Future<void> _insertContribution({
    required String goalId,
    String? walletId,
    required int amount,
    String? note,
    required int occurredAt,
    required int createdAt,
  }) async {
    await _db
        .into(_db.savingContributions)
        .insert(
          SavingContributionsCompanion.insert(
            id: _uuid.v4(),
            goalId: goalId,
            walletId: Value(walletId),
            amount: amount,
            note: Value(note),
            occurredAt: occurredAt,
            createdAt: createdAt,
            updatedAt: createdAt,
          ),
        );
  }

  /// Deleting one deposit. The money automatically goes back to the original wallet because
  /// the wallet balance simply adds up the deposits that have not yet been removed.
  ///
  /// A transfer row is written in pairs. Cancelling either side also cancels the
  /// partner row in the same transaction so the savings ledger stays balanced.
  Future<void> deleteDeposit(String id) async {
    AppLog.instance.info(AppLogArea.action, 'goal_contribution_deleted');
    final now = DateTime.now().millisecondsSinceEpoch;
    final deposit = await (_db.select(
      _db.savingContributions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (deposit == null) return;

    final note = deposit.note ?? '';
    final transferOut = deposit.amount < 0 && note.startsWith('Transfer ke ');
    final transferIn = deposit.amount > 0 && note.startsWith('Transfer dari ');
    final isTransfer = transferOut || transferIn;

    await _db.transaction(() async {
      final ids = <String>[id];
      final goalIds = <String>{deposit.goalId};

      if (isTransfer) {
        final partner = await _findTransferPartner(
          deposit,
          outgoing: transferOut,
        );
        if (partner != null) {
          ids.add(partner.id);
          goalIds.add(partner.goalId);
        }
      }

      await (_db.update(
        _db.savingContributions,
      )..where((t) => t.id.isIn(ids))).write(
        SavingContributionsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      for (final goalId in goalIds) {
        await _updateAchieved(goalId);
      }
    });
  }

  Future<SavingsContribution?> _findTransferPartner(
    SavingsContribution deposit, {
    required bool outgoing,
  }) async {
    final candidates =
        await (_db.select(_db.savingContributions)..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.createdAt.equals(deposit.createdAt) &
                  t.occurredAt.equals(deposit.occurredAt) &
                  t.amount.equals(-deposit.amount),
            ))
            .get();
    for (final candidate in candidates) {
      if (candidate.id == deposit.id || candidate.goalId == deposit.goalId) {
        continue;
      }
      final candidateNote = candidate.note ?? '';
      final reciprocal = outgoing
          ? candidateNote.startsWith('Transfer dari ')
          : candidateNote.startsWith('Transfer ke ');
      if (reciprocal) return candidate;
    }
    return null;
  }

  /// Whether the target has any active transfer contribution.
  Future<bool> hasTransfers(String goalId) async {
    final row =
        await (_db.select(_db.savingContributions)
              ..where(
                (t) =>
                    t.goalId.equals(goalId) &
                    t.deletedAt.isNull() &
                    (t.note.like('Transfer ke %') |
                        t.note.like('Transfer dari %')),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  /// Aligns the "achieved" marker with the current collected total.
  ///
  /// Public so transaction changes sourced from a target (expense, edit, or
  /// delete) can keep the same marker consistent without duplicating SQL.
  Future<void> refreshAchieved(String goalId) => _updateAchieved(goalId);

  Future<void> _updateAchieved(String goalId) async {
    final target = await (_db.select(
      _db.savingGoals,
    )..where((t) => t.id.equals(goalId))).getSingleOrNull();
    if (target == null) return;
    final collected = await _balanceCollected(goalId);
    final achieved = collected >= target.targetAmount;

    // Withdrawing funds can mean that the target has not been achieved again, so it is a marker
    // it must be removable, not just installed once.
    if (achieved && target.achievedAt == null) {
      await (_db.update(
        _db.savingGoals,
      )..where((t) => t.id.equals(goalId))).write(
        SavingGoalsCompanion(
          achievedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    } else if (!achieved && target.achievedAt != null) {
      await (_db.update(_db.savingGoals)..where((t) => t.id.equals(goalId)))
          .write(const SavingGoalsCompanion(achievedAt: Value(null)));
    }
  }

  /// Current savings balance: active deposits minus paid expenses
  /// from this target.
  ///
  /// The old name `_totalKontribusi` is no longer appropriate: since spending can be
  /// sourced from savings, the deposit figure alone does not represent remaining funds
  /// there is.
  Future<int> _balanceCollected(String goalId) async {
    final results = await _db
        .customSelect(
          '''
SELECT
  COALESCE((SELECT SUM(amount) FROM saving_contributions
      WHERE goal_id = ? AND deleted_at IS NULL), 0)
  - COALESCE((SELECT SUM(amount) FROM transactions
      WHERE goal_id = ? AND type = 'expense' AND deleted_at IS NULL), 0)
  AS total
''',
          variables: [Variable<String>(goalId), Variable<String>(goalId)],
          readsFrom: {_db.savingContributions, _db.transactions},
        )
        .getSingle();
    return results.read<int>('total');
  }

  /// Delete the target **along with all deposits**, and return the funds
  /// to the original wallet.
  ///
  /// The wallet balance is calculated from deposits that have not yet been cleared (see
  /// `_sqlSaldoDompet`), so marking a deposit as deleted automatically restores
  /// the money to the wallet that used to be the source — without moving the numbers to
  /// another table and no money suddenly disappeared.
  ///
  /// **Walletless** deposits do not affect any wallets in the first place
  /// (the money is considered to be owned outside the wallet), so there is nothing
  /// returned; the row remains marked deleted along with the target.
  /// **Transfers touching the target are cancelled on both sides** so the
  /// other target does not keep money created or lose money consumed by a
  /// deleted counterpart. Both are done in one transaction.
  Future<void> delete(String id) async {
    AppLog.instance.info(AppLogArea.action, 'goal_deleted');
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db.transaction(() async {
      final active = await (_db.select(
        _db.savingContributions,
      )..where((t) => t.goalId.equals(id) & t.deletedAt.isNull())).get();
      final ids = <String>{for (final row in active) row.id};
      final affectedGoals = <String>{id};

      for (final row in active) {
        final note = row.note ?? '';
        final outgoing = row.amount < 0 && note.startsWith('Transfer ke ');
        final incoming = row.amount > 0 && note.startsWith('Transfer dari ');
        if (!outgoing && !incoming) continue;
        final partner = await _findTransferPartner(row, outgoing: outgoing);
        if (partner != null) {
          ids.add(partner.id);
          affectedGoals.add(partner.goalId);
        }
      }

      await (_db.update(
        _db.savingContributions,
      )..where((t) => t.id.isIn(ids))).write(
        SavingContributionsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );

      await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
        SavingGoalsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      for (final goalId in affectedGoals.where((goalId) => goalId != id)) {
        await _updateAchieved(goalId);
      }
    });
  }

  /// The total funds that will return to the wallet when this target is deleted, are grouped
  /// per wallet. Use the confirmation screen so that the results are clear beforehand
  /// user presses delete.
  Future<Map<String, int>> fundBackPerWallet(String goalId) async {
    final row = await _db
        .customSelect(
          'SELECT wallet_id, COALESCE(SUM(amount), 0) AS total_amount '
          'FROM saving_contributions '
          'WHERE goal_id = ? AND deleted_at IS NULL AND wallet_id IS NOT NULL '
          'GROUP BY wallet_id',
          variables: [Variable<String>(goalId)],
          readsFrom: {_db.savingContributions},
        )
        .get();
    return {
      for (final b in row)
        if (b.read<int>('total_amount') != 0)
          b.read<String>('wallet_id'): b.read<int>('total_amount'),
    };
  }
}
