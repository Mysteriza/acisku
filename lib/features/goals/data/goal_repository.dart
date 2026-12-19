import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';

/// Progress of one savings target, referred to via target ID.
typedef GoalProgress = ({
  String goalId,
  String nama,
  int collected,
  int target,
});

/// One line of savings history: the deposit and the wallet it came from.
typedef RowDeposit = ({SavingsContribution deposit, String? nameWallet});

class GoalRepository {
  GoalRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<SavingsGoal>> watchActive() =>
      (_db.select(_db.savingGoals)
            ..where((t) => t.dihapusPada.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.dibuatPada)]))
          .watch();

  Stream<List<GoalProgress>> watchProgress() {
    return _db
        .customSelect(
          '''
SELECT g.id AS goal_id,
       g.nama AS nama,
       COALESCE(c.total, 0) - COALESCE(p.total, 0) AS terkumpul,
       g.target_nominal AS target
FROM saving_goals g
LEFT JOIN (
  SELECT goal_id, SUM(nominal) AS total
  FROM saving_contributions
  WHERE dihapus_pada IS NULL
  GROUP BY goal_id
) c ON c.goal_id = g.id
LEFT JOIN (
  SELECT goal_id, SUM(nominal) AS total
  FROM transactions
  WHERE dihapus_pada IS NULL AND tipe = 'pengeluaran' AND goal_id IS NOT NULL
  GROUP BY goal_id
) p ON p.goal_id = g.id
WHERE g.dihapus_pada IS NULL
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
                  nama: r.read<String>('nama'),
                  collected: r.read<int>('terkumpul'),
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
            _db.savingContributions.dihapusPada.isNull() &
                _db.savingContributions.goalId.equals(goalId),
          )
          ..orderBy([
            OrderingTerm.desc(_db.savingContributions.terjadiPada),
            OrderingTerm.desc(_db.savingContributions.dibuatPada),
          ]);

    if (limit != null) query.limit(limit);

    return query.watch().map(
      (row) => row
          .map(
            (r) => (
              deposit: r.readTable(_db.savingContributions),
              nameWallet: r.readTableOrNull(_db.wallets)?.nama,
            ),
          )
          .toList(),
    );
  }

  Future<String> save({
    String? id,
    required String nama,
    required int targetNominal,
    DateTime? tenggat,
    required String ikon,
    required int warna,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan target (${id == null ? 'baru' : 'ubah'}).',
    );
    final now = DateTime.now().millisecondsSinceEpoch;

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.savingGoals)
          .insert(
            SavingGoalsCompanion.insert(
              id: baru,
              nama: nama,
              targetNominal: targetNominal,
              tenggat: Value(tenggat?.millisecondsSinceEpoch),
              ikon: Value(ikon),
              warna: Value(warna),
              dibuatPada: now,
              diubahPada: now,
            ),
          );
      return baru;
    }

    await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
      SavingGoalsCompanion(
        nama: Value(nama),
        targetNominal: Value(targetNominal),
        tenggat: Value(tenggat?.millisecondsSinceEpoch),
        ikon: Value(ikon),
        warna: Value(warna),
        diubahPada: Value(now),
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
    required int nominal,
    String? catatan,
    DateTime? terjadiPada,
  }) async {
    LogDebug.instance.info('[aksi] tambah dana target.');
    await _recordDeposit(
      goalId: goalId,
      walletId: walletId,
      nominal: nominal,
      catatan: catatan,
      terjadiPada: terjadiPada,
    );
  }

  /// Withdraw funds from the target and return them to the wallet.
  ///
  /// Deposits are kept as negative nominal. Wallet balance is calculated from
  /// `- SUM(nominal setoran)`, so negative numbers automatically increase the balance
  /// new tableless destination wallet.
  Future<void> withdrawFund({
    required String goalId,
    String? walletId,
    required int nominal,
    String? catatan,
    DateTime? terjadiPada,
  }) async {
    LogDebug.instance.info('[aksi] tarik dana target.');
    if (nominal <= 0) return;
    await _recordDeposit(
      goalId: goalId,
      walletId: walletId,
      nominal: -nominal,
      catatan: catatan,
      terjadiPada: terjadiPada,
    );
  }

  /// Set total savings to [Newbalance].
  ///
  /// The difference is recorded as one adjustment line without wallet, so
  /// the balance of any wallet does not change.
  Future<void> adjustBalance({
    required String goalId,
    required int balanceBaru,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final difference = balanceBaru - await _balanceCollected(goalId);
    if (difference == 0) return;

    await _recordDeposit(
      goalId: goalId,
      nominal: difference,
      catatan: 'Penyesuaian saldo',
      now: now,
    );
  }

  Future<void> _recordDeposit({
    required String goalId,
    required int nominal,
    String? walletId,
    String? catatan,
    DateTime? terjadiPada,
    int? now,
  }) async {
    final timeNow = now ?? DateTime.now().millisecondsSinceEpoch;
    final time = (terjadiPada ?? DateTime.now()).millisecondsSinceEpoch;

    await _db.transaction(() async {
      await _db
          .into(_db.savingContributions)
          .insert(
            SavingContributionsCompanion.insert(
              id: _uuid.v4(),
              goalId: goalId,
              walletId: Value(walletId),
              nominal: nominal,
              catatan: Value(catatan),
              terjadiPada: time,
              dibuatPada: timeNow,
              diubahPada: timeNow,
            ),
          );
      await _updateAchieved(goalId);
    });
  }

  /// Deleting one deposit. The money automatically goes back to the original wallet because
  /// the wallet balance simply adds up the deposits that have not yet been removed.
  Future<void> deleteDeposit(String id) async {
    LogDebug.instance.info('[aksi] hapus setoran target.');
    final now = DateTime.now().millisecondsSinceEpoch;
    final deposit = await (_db.select(
      _db.savingContributions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (deposit == null) return;

    await _db.transaction(() async {
      await (_db.update(
        _db.savingContributions,
      )..where((t) => t.id.equals(id))).write(
        SavingContributionsCompanion(
          dihapusPada: Value(now),
          diubahPada: Value(now),
        ),
      );
      await _updateAchieved(deposit.goalId);
    });
  }

  /// Aligns the "achieved" marker with the current collected total.
  Future<void> _updateAchieved(String goalId) async {
    final target = await (_db.select(
      _db.savingGoals,
    )..where((t) => t.id.equals(goalId))).getSingle();
    final collected = await _balanceCollected(goalId);
    final achieved = collected >= target.targetNominal;

    // Withdrawing funds can mean that the target has not been achieved again, so it is a marker
    // it must be removable, not just installed once.
    if (achieved && target.tercapaiPada == null) {
      await (_db.update(
        _db.savingGoals,
      )..where((t) => t.id.equals(goalId))).write(
        SavingGoalsCompanion(
          tercapaiPada: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    } else if (!achieved && target.tercapaiPada != null) {
      await (_db.update(_db.savingGoals)..where((t) => t.id.equals(goalId)))
          .write(const SavingGoalsCompanion(tercapaiPada: Value(null)));
    }
  }

  /// Current savings balance: active deposits minus paid expenses
  /// from this target.
  ///
  /// The old name `_totalKontribusi` is no longer appropriate: since spending can
  /// sourced from savings, the deposit figure alone does not represent remaining funds
  /// there is.
  Future<int> _balanceCollected(String goalId) async {
    final results = await _db
        .customSelect(
          '''
SELECT
  COALESCE((SELECT SUM(nominal) FROM saving_contributions
      WHERE goal_id = ? AND dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(nominal) FROM transactions
      WHERE goal_id = ? AND tipe = 'pengeluaran' AND dihapus_pada IS NULL), 0)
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
  /// Both are done in one transaction: failure in the middle means no
  /// something has changed.
  Future<void> delete(String id) async {
    LogDebug.instance.info('[aksi] hapus target.');
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db.transaction(() async {
      await (_db.update(
        _db.savingContributions,
      )..where((t) => t.goalId.equals(id) & t.dihapusPada.isNull())).write(
        SavingContributionsCompanion(
          dihapusPada: Value(now),
          diubahPada: Value(now),
        ),
      );

      await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
        SavingGoalsCompanion(dihapusPada: Value(now), diubahPada: Value(now)),
      );
    });
  }

  /// The total funds that will return to the wallet when this target is deleted, are grouped
  /// per wallet. Use the confirmation screen so that the results are clear beforehand
  /// user presses delete.
  Future<Map<String, int>> fundBackPerWallet(String goalId) async {
    final row = await _db
        .customSelect(
          'SELECT wallet_id, COALESCE(SUM(nominal), 0) AS jumlah '
          'FROM saving_contributions '
          'WHERE goal_id = ? AND dihapus_pada IS NULL AND wallet_id IS NOT NULL '
          'GROUP BY wallet_id',
          variables: [Variable<String>(goalId)],
          readsFrom: {_db.savingContributions},
        )
        .get();
    return {
      for (final b in row)
        if (b.read<int>('jumlah') != 0)
          b.read<String>('wallet_id'): b.read<int>('jumlah'),
    };
  }
}
