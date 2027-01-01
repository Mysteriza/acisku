import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../goals/data/goal_repository.dart';

/// The transaction line is complete with category and source of funds, so that the UI doesn't
/// need additional query per row.
///
/// Exactly one of [wallet] or [savings] is filled: expenses can be paid
/// from wallet balance or from target savings funds.
typedef RowTransaction = ({
  Transaction transaction,
  Category category,
  Wallet? wallet,
  SavingsGoal? savings,
});

/// One note that has been used, along with the last category for the note
/// that. Used as a quick fill-in and as a category learning resource.
///
/// [categoryId] `null` means the record belongs to a funds transfer, which it does
/// uncategorized.
class NoteHistory {
  const NoteHistory({required this.note, this.categoryId});

  final String note;
  final String? categoryId;
}

class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  /// The basis of all transaction row queries: category is required, while source
  /// funds can be wallet **or** savings — that's why the two joins are outer.
  /// Inner join will eliminate all expenses from savings.
  JoinedSelectStatement<HasResultSet, dynamic> _basic() {
    return _db.select(_db.transactions).join([
      innerJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.transactions.categoryId),
      ),
      leftOuterJoin(
        _db.wallets,
        _db.wallets.id.equalsExp(_db.transactions.walletId),
      ),
      leftOuterJoin(
        _db.savingGoals,
        _db.savingGoals.id.equalsExp(_db.transactions.goalId),
      ),
    ]);
  }

  List<RowTransaction> _mapit(List<TypedResult> row) {
    return row
        .map(
          (r) => (
            transaction: r.readTable(_db.transactions),
            category: r.readTable(_db.categories),
            wallet: r.readTableOrNull(_db.wallets),
            savings: r.readTableOrNull(_db.savingGoals),
          ),
        )
        .toList();
  }

  /// Transactions on one local day.
  Stream<List<RowTransaction>> watchDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59, 999);

    final query = _basic()
      ..where(
        _db.transactions.deletedAt.isNull() &
            _db.transactions.occurredAt.isBetweenValues(
              start.millisecondsSinceEpoch,
              end.millisecondsSinceEpoch,
            ),
      )
      ..orderBy([OrderingTerm.desc(_db.transactions.occurredAt)]);

    return query.watch().map(_mapit);
  }

  /// Search and filter for the History screen.
  Stream<List<RowTransaction>> search({
    String? word,
    String? type,
    String? walletId,
    List<String> categoryIds = const [],
    int? minAmount,
    int? maxAmount,
    int limit = 50,
  }) {
    final query = _basic()..where(_db.transactions.deletedAt.isNull());

    if (type != null && type.isNotEmpty) {
      query.where(_db.transactions.type.equals(type));
    }
    if (walletId != null && walletId.isNotEmpty) {
      query.where(_db.transactions.walletId.equals(walletId));
    }
    if (categoryIds.isNotEmpty) {
      query.where(_db.transactions.categoryId.isIn(categoryIds));
    }
    if (minAmount != null) {
      query.where(_db.transactions.amount.isBiggerOrEqualValue(minAmount));
    }
    if (maxAmount != null) {
      query.where(_db.transactions.amount.isSmallerOrEqualValue(maxAmount));
    }
    if (word != null && word.trim().isNotEmpty) {
      final pola = '%${word.trim()}%';
      query.where(
        _db.transactions.note.like(pola) |
            _db.categories.name.like(pola) |
            _db.wallets.name.like(pola) |
            _db.savingGoals.name.like(pola),
      );
    }

    query
      ..orderBy([OrderingTerm.desc(_db.transactions.occurredAt)])
      ..limit(limit);

    return query.watch().map(_mapit);
  }

  Future<Transaction?> searchOne(String id) => (_db.select(
    _db.transactions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Type for fund transfer records.
  ///
  /// The move lives in its own table, so this value is never entered
  /// column `type` transaction table; it is only used as a history key
  /// Note that Expenditures, Inputs and Transfers do not mix.
  static const String typeTransfer = 'transfer';

  bool _moveFund(String type) => type == typeTransfer;

  /// How many active rows use this record, **only for that type**.
  ///
  /// Notes that have the same text on Expenditures and Income are two entries
  /// different, so the calculations are separated.
  Future<int> amountNote(String note, {required String type}) async {
    if (_moveFund(type)) {
      final query = _db.selectOnly(_db.transfers)
        ..addColumns([_db.transfers.id.count()])
        ..where(
          _db.transfers.note.equals(note) & _db.transfers.deletedAt.isNull(),
        );
      final results = await query.getSingle();
      return results.read(_db.transfers.id.count()) ?? 0;
    }

    final query = _db.selectOnly(_db.transactions)
      ..addColumns([_db.transactions.id.count()])
      ..where(
        _db.transactions.note.equals(note) &
            _db.transactions.type.equals(type) &
            _db.transactions.deletedAt.isNull(),
      );
    final results = await query.getSingle();
    return results.read(_db.transactions.id.count()) ?? 0;
  }

  /// Replaces the note text on the row of the type that uses it.
  ///
  /// Notes are not separate entities, so renaming them is only possible
  /// This is done by changing the text. Amount, wallet, category and date
  /// untouched, and other types do not change.
  Future<int> replaceNote({
    required String previous,
    required String fresh,
    required String type,
  }) async {
    final neat = fresh.trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    if (_moveFund(type)) {
      return (_db.update(
        _db.transfers,
      )..where((t) => t.note.equals(previous) & t.deletedAt.isNull())).write(
        TransfersCompanion(
          note: Value(neat.isEmpty ? null : neat),
          updatedAt: Value(now),
        ),
      );
    }

    return (_db.update(_db.transactions)..where(
          (t) =>
              t.note.equals(previous) &
              t.type.equals(type) &
              t.deletedAt.isNull(),
        ))
        .write(
          TransactionsCompanion(
            note: Value(neat.isEmpty ? null : neat),
            updatedAt: Value(now),
          ),
        );
  }

  /// Removes the note text from the row of the type that uses it.
  ///
  /// The line remains; only the notes are left blank.
  Future<int> deleteNote(String note, {required String type}) async {
    AppLog.instance.info(
      AppLogArea.action,
      'note_deleted',
      fields: {'type': type},
    );
    final now = DateTime.now().millisecondsSinceEpoch;

    if (_moveFund(type)) {
      return (_db.update(
        _db.transfers,
      )..where((t) => t.note.equals(note) & t.deletedAt.isNull())).write(
        TransfersCompanion(note: const Value(null), updatedAt: Value(now)),
      );
    }

    return (_db.update(_db.transactions)..where(
          (t) =>
              t.note.equals(note) & t.type.equals(type) & t.deletedAt.isNull(),
        ))
        .write(
          TransactionsCompanion(note: const Value(null), updatedAt: Value(now)),
        );
  }

  /// Note the type [type] along with the final category, newest first.
  ///
  /// The source is the table that stores the transactions, so the records are lost when
  /// the rows are deleted and there is no separate list that can get stale. For
  /// [Transfertype] is the source table `transfers`, which has no category.
  ///
  /// `category_id` is a naked column with one aggregate `MAX()`, and
  /// SQLite guarantees that the naked column is taken from the row that returned the value
  /// maximum — that is the category of last usage, not just any row.
  Stream<List<NoteHistory>> watchNoteHistory({
    required String type,
    int limit = 50,
    String? categoryId,
  }) {
    if (_moveFund(type)) {
      return _db
          .customSelect(
            '''
SELECT note, MAX(occurred_at) AS latest
FROM transfers
WHERE deleted_at IS NULL
  AND note IS NOT NULL
  AND TRIM(note) <> ''
GROUP BY note
ORDER BY latest DESC
LIMIT ?
''',
            variables: [Variable<int>(limit)],
            readsFrom: {_db.transfers},
          )
          .watch()
          .map(
            (row) => [
              for (final b in row) NoteHistory(note: b.read<String>('note')),
            ],
          );
    }

    final filterOutCategory = categoryId == null ? '' : 'AND category_id = ?';

    return _db
        .customSelect(
          '''
SELECT note, category_id, MAX(occurred_at) AS latest
FROM transactions
WHERE deleted_at IS NULL
  AND source != 'adjustment'
  AND type = ?
  AND note IS NOT NULL
  AND TRIM(note) <> ''
  $filterOutCategory
GROUP BY note
ORDER BY latest DESC
LIMIT ?
''',
          variables: [
            Variable<String>(type),
            if (categoryId != null) Variable<String>(categoryId),
            Variable<int>(limit),
          ],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map(
          (row) => [
            for (final b in row)
              NoteHistory(
                note: b.read<String>('note'),
                categoryId: b.read<String>('category_id'),
              ),
          ],
        );
  }

  /// Save new transactions or update existing ones.
  ///
  /// [walletId] and [goalId] cancel each other out: exactly one must be entered.
  /// Expenses may be paid from savings, provided there are sufficient funds —
  /// checked **inside** the database transaction so that the two stores are
  /// Walking close to each other doesn't make them both pass.
  ///
  /// [id] on the row being modified does not count as current usage
  /// check remaining savings funds: change the amount value of 30,000 to 60,000 on
  /// savings of 100,000 should be allowed, because 30,000 belongs to the line itself.
  Future<String> save({
    String? id,
    required String type,
    required int amount,
    String? walletId,
    String? goalId,
    required String categoryId,
    String? note,
    required DateTime occurredAt,
    String source = TransactionSource.manual,
  }) async {
    AppLog.instance.info(
      AppLogArea.action,
      'transaction_saved',
      fields: {'operation': id == null ? 'create' : 'update', 'type': type},
    );
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Nominal transaksi harus lebih besar dari nol.',
      );
    }
    if ((walletId == null) == (goalId == null)) {
      throw ArgumentError(
        'Transaksi harus punya tepat satu sumber dana: dompet atau tabungan.',
      );
    }
    if (goalId != null && type != TransactionType.expense) {
      throw ArgumentError.value(
        type,
        'type',
        'Pemasukan hanya bisa masuk ke dompet. Menambah dana tabungan '
            'dilakukan dari halaman target.',
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final time = occurredAt.millisecondsSinceEpoch;

    return _db.transaction(() async {
      final previous = id == null ? null : await searchOne(id);
      if (walletId != null) await _requireActiveWallet(walletId);
      if (goalId != null) {
        final available = await fundSavings(goalId, exceptTransaction: id);
        if (amount > available) {
          throw FundNotEnoughFailure(
            'Dana tabungan tidak cukup. Tersisa '
            '${formatRupiah(available)}.',
          );
        }
      }

      if (id == null) {
        final fresh = _uuid.v4();
        await _db
            .into(_db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: fresh,
                type: type,
                amount: amount,
                walletId: Value(walletId),
                goalId: Value(goalId),
                categoryId: categoryId,
                note: Value(note),
                occurredAt: time,
                source: Value(source),
                createdAt: now,
                updatedAt: now,
              ),
            );
        if (goalId != null) {
          await GoalRepository(_db).refreshAchieved(goalId);
        }
        return fresh;
      }

      await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          type: Value(type),
          amount: Value(amount),
          walletId: Value(walletId),
          goalId: Value(goalId),
          categoryId: Value(categoryId),
          note: Value(note),
          occurredAt: Value(time),
          updatedAt: Value(now),
        ),
      );
      final goals = GoalRepository(_db);
      if (previous?.goalId != null && previous!.goalId != goalId) {
        await goals.refreshAchieved(previous.goalId!);
      }
      if (goalId != null) await goals.refreshAchieved(goalId);
      return id;
    });
  }

  /// Savings funds that can still be used.
  ///
  /// Target balance = active deposit amount − expenses paid from the target
  /// that. [exceptTransaction] is used when changing a row: the amount of that row
  /// considered unused so that changes can still be saved.
  Future<int> fundSavings(String goalId, {String? exceptTransaction}) async {
    final results = await _db
        .customSelect(
          '''
SELECT
  COALESCE((SELECT SUM(amount) FROM saving_contributions
      WHERE goal_id = ? AND deleted_at IS NULL), 0)
  - COALESCE((SELECT SUM(amount) FROM transactions
      WHERE goal_id = ? AND type = 'expense' AND deleted_at IS NULL
        AND (? IS NULL OR id <> ?)), 0)
  AS available
''',
          variables: [
            Variable<String>(goalId),
            Variable<String>(goalId),
            Variable<String>(exceptTransaction),
            Variable<String>(exceptTransaction),
          ],
          readsFrom: {_db.savingContributions, _db.transactions},
        )
        .getSingle();
    return results.read<int>('available');
  }

  Future<void> delete(String id) async {
    AppLog.instance.info(AppLogArea.action, 'transaction_deleted');
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final previous = await searchOne(id);
      await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      if (previous?.goalId != null) {
        await GoalRepository(_db).refreshAchieved(previous!.goalId!);
      }
    });
  }

  Future<String> saveTransfer({
    String? id,
    required String fromWalletId,
    required String toWalletId,
    required int amount,
    String? note,
    required DateTime occurredAt,
  }) async {
    AppLog.instance.info(
      AppLogArea.action,
      'wallet_transfer_saved',
      fields: {'operation': id == null ? 'create' : 'update'},
    );
    // Transfers to the same wallet do not change any balance, however
    // leaving behind two confusing lines of history. UI has rejected it;
    // checking here closes other paths (import, future code).
    if (fromWalletId == toWalletId) {
      throw ArgumentError.value(
        toWalletId,
        'keWalletId',
        'Dompet asal dan tujuan tidak boleh sama.',
      );
    }
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Nominal transfer harus lebih besar dari nol.',
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final time = occurredAt.millisecondsSinceEpoch;

    return _db.transaction(() async {
      final wallets =
          await (_db.select(_db.wallets)..where(
                (t) =>
                    t.id.isIn([fromWalletId, toWalletId]) &
                    t.deletedAt.isNull() &
                    t.archived.equals(false),
              ))
              .get();
      if (wallets.length < 2) {
        throw const TransferFailure('Dompet asal atau tujuan tidak ditemukan.');
      }

      if (id == null) {
        final fresh = _uuid.v4();
        await _db
            .into(_db.transfers)
            .insert(
              TransfersCompanion.insert(
                id: fresh,
                fromWalletId: fromWalletId,
                toWalletId: toWalletId,
                amount: amount,
                note: Value(note),
                occurredAt: time,
                createdAt: now,
                updatedAt: now,
              ),
            );
        return fresh;
      }

      await (_db.update(_db.transfers)..where((t) => t.id.equals(id))).write(
        TransfersCompanion(
          fromWalletId: Value(fromWalletId),
          toWalletId: Value(toWalletId),
          amount: Value(amount),
          note: Value(note),
          occurredAt: Value(time),
          updatedAt: Value(now),
        ),
      );
      return id;
    });
  }

  Future<void> _requireActiveWallet(String walletId) async {
    final wallet =
        await (_db.select(_db.wallets)..where(
              (t) =>
                  t.id.equals(walletId) &
                  t.deletedAt.isNull() &
                  t.archived.equals(false),
            ))
            .getSingleOrNull();
    if (wallet == null) {
      throw const TransferFailure(
        'Dompet sumber tidak ditemukan atau sudah dihapus.',
      );
    }
  }

  /// The earliest transaction date is used as a sliding day limit.
  Future<DateTime?> dateEarliest() async {
    final results = await _db
        .customSelect(
          '''
SELECT MIN(occurred_at) AS awal FROM (
  SELECT occurred_at FROM transactions WHERE deleted_at IS NULL
  UNION ALL
  SELECT occurred_at FROM transfers WHERE deleted_at IS NULL
  UNION ALL
  SELECT occurred_at FROM saving_contributions
  WHERE deleted_at IS NULL
    AND (
      wallet_id IS NOT NULL
      OR note LIKE 'Transfer ke %'
      OR note LIKE 'Transfer dari %'
    )
)
''',
          readsFrom: {_db.transactions, _db.transfers, _db.savingContributions},
        )
        .getSingle();
    final value = results.data['awal'];
    if (value is! int) return null;
    return DateTime.fromMillisecondsSinceEpoch(value);
  }

  /// Permanently delete all transactions (reset, not soft delete).
  Future<void> deleteAll() async {
    AppLog.instance.info(AppLogArea.action, 'transactions_deleted');
    await _db.delete(_db.transactions).go();
    await _db.delete(_db.transfers).go();
  }
}
