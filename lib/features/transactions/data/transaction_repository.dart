import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';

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
  const NoteHistory({required this.catatan, this.categoryId});

  final String catatan;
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
        _db.transactions.dihapusPada.isNull() &
            _db.transactions.terjadiPada.isBetweenValues(
              start.millisecondsSinceEpoch,
              end.millisecondsSinceEpoch,
            ),
      )
      ..orderBy([OrderingTerm.desc(_db.transactions.terjadiPada)]);

    return query.watch().map(_mapit);
  }

  /// Search and filter for the History screen.
  Stream<List<RowTransaction>> search({
    String? kata,
    String? tipe,
    String? walletId,
    List<String> categoryIds = const [],
    int? minNominal,
    int? maxNominal,
    int limit = 50,
  }) {
    final query = _basic()..where(_db.transactions.dihapusPada.isNull());

    if (tipe != null && tipe.isNotEmpty) {
      query.where(_db.transactions.tipe.equals(tipe));
    }
    if (walletId != null && walletId.isNotEmpty) {
      query.where(_db.transactions.walletId.equals(walletId));
    }
    if (categoryIds.isNotEmpty) {
      query.where(_db.transactions.categoryId.isIn(categoryIds));
    }
    if (minNominal != null) {
      query.where(_db.transactions.nominal.isBiggerOrEqualValue(minNominal));
    }
    if (maxNominal != null) {
      query.where(_db.transactions.nominal.isSmallerOrEqualValue(maxNominal));
    }
    if (kata != null && kata.trim().isNotEmpty) {
      final pola = '%${kata.trim()}%';
      query.where(
        _db.transactions.catatan.like(pola) |
            _db.categories.nama.like(pola) |
            _db.wallets.nama.like(pola),
      );
    }

    query
      ..orderBy([OrderingTerm.desc(_db.transactions.terjadiPada)])
      ..limit(limit);

    return query.watch().map(_mapit);
  }

  Future<Transaction?> searchOne(String id) => (_db.select(
    _db.transactions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Type for fund transfer records.
  ///
  /// The move lives in its own table, so this value is never entered
  /// column `tipe` transaction table; it is only used as a history key
  /// Note that Expenditures, Inputs and Transfers do not mix.
  static const String typeTransfer = 'transfer';

  bool _moveFund(String tipe) => tipe == typeTransfer;

  /// How many active rows use this record, **only for that type**.
  ///
  /// Notes that have the same text on Expenditures and Income are two entries
  /// different, so the calculations are separated.
  Future<int> amountNote(String catatan, {required String tipe}) async {
    if (_moveFund(tipe)) {
      final query = _db.selectOnly(_db.transfers)
        ..addColumns([_db.transfers.id.count()])
        ..where(
          _db.transfers.catatan.equals(catatan) &
              _db.transfers.dihapusPada.isNull(),
        );
      final results = await query.getSingle();
      return results.read(_db.transfers.id.count()) ?? 0;
    }

    final query = _db.selectOnly(_db.transactions)
      ..addColumns([_db.transactions.id.count()])
      ..where(
        _db.transactions.catatan.equals(catatan) &
            _db.transactions.tipe.equals(tipe) &
            _db.transactions.dihapusPada.isNull(),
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
    required String lama,
    required String baru,
    required String tipe,
  }) async {
    final neat = baru.trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    if (_moveFund(tipe)) {
      return (_db.update(
        _db.transfers,
      )..where((t) => t.catatan.equals(lama) & t.dihapusPada.isNull())).write(
        TransfersCompanion(
          catatan: Value(neat.isEmpty ? null : neat),
          diubahPada: Value(now),
        ),
      );
    }

    return (_db.update(_db.transactions)..where(
          (t) =>
              t.catatan.equals(lama) &
              t.tipe.equals(tipe) &
              t.dihapusPada.isNull(),
        ))
        .write(
          TransactionsCompanion(
            catatan: Value(neat.isEmpty ? null : neat),
            diubahPada: Value(now),
          ),
        );
  }

  /// Removes the note text from the row of the type that uses it.
  ///
  /// The line remains; only the notes are left blank.
  Future<int> deleteNote(String catatan, {required String tipe}) async {
    LogDebug.instance.info('[aksi] hapus catatan ($tipe).');
    final now = DateTime.now().millisecondsSinceEpoch;

    if (_moveFund(tipe)) {
      return (_db.update(_db.transfers)
            ..where((t) => t.catatan.equals(catatan) & t.dihapusPada.isNull()))
          .write(
            TransfersCompanion(
              catatan: const Value(null),
              diubahPada: Value(now),
            ),
          );
    }

    return (_db.update(_db.transactions)..where(
          (t) =>
              t.catatan.equals(catatan) &
              t.tipe.equals(tipe) &
              t.dihapusPada.isNull(),
        ))
        .write(
          TransactionsCompanion(
            catatan: const Value(null),
            diubahPada: Value(now),
          ),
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
    required String tipe,
    int limit = 50,
    String? categoryId,
  }) {
    if (_moveFund(tipe)) {
      return _db
          .customSelect(
            '''
SELECT catatan, MAX(terjadi_pada) AS terakhir
FROM transfers
WHERE dihapus_pada IS NULL
  AND catatan IS NOT NULL
  AND TRIM(catatan) <> ''
GROUP BY catatan
ORDER BY terakhir DESC
LIMIT ?
''',
            variables: [Variable<int>(limit)],
            readsFrom: {_db.transfers},
          )
          .watch()
          .map(
            (row) => [
              for (final b in row)
                NoteHistory(catatan: b.read<String>('catatan')),
            ],
          );
    }

    final filterOutCategory = categoryId == null ? '' : 'AND category_id = ?';

    return _db
        .customSelect(
          '''
SELECT catatan, category_id, MAX(terjadi_pada) AS terakhir
FROM transactions
WHERE dihapus_pada IS NULL
  AND sumber != 'penyesuaian'
  AND tipe = ?
  AND catatan IS NOT NULL
  AND TRIM(catatan) <> ''
  $filterOutCategory
GROUP BY catatan
ORDER BY terakhir DESC
LIMIT ?
''',
          variables: [
            Variable<String>(tipe),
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
                catatan: b.read<String>('catatan'),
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
  /// check remaining savings funds: change the nominal value of 30,000 to 60,000 on
  /// savings of 100,000 should be allowed, because 30,000 belongs to the line itself.
  Future<String> save({
    String? id,
    required String tipe,
    required int nominal,
    String? walletId,
    String? goalId,
    required String categoryId,
    String? catatan,
    required DateTime terjadiPada,
    String sumber = TransactionSource.manual,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan transaksi $tipe${id == null ? ' baru' : ' (ubah)'}.',
    );
    if (nominal <= 0) {
      throw ArgumentError.value(
        nominal,
        'nominal',
        'Nominal transaksi harus lebih besar dari nol.',
      );
    }
    if ((walletId == null) == (goalId == null)) {
      throw ArgumentError(
        'Transaksi harus punya tepat satu sumber dana: dompet atau tabungan.',
      );
    }
    if (goalId != null && tipe != TransactionType.expense) {
      throw ArgumentError.value(
        tipe,
        'tipe',
        'Pemasukan hanya bisa masuk ke dompet. Menambah dana tabungan '
            'dilakukan dari halaman target.',
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final time = terjadiPada.millisecondsSinceEpoch;

    return _db.transaction(() async {
      if (goalId != null) {
        final available = await fundSavings(goalId, exceptTransaction: id);
        if (nominal > available) {
          throw FundNotEnoughFailure(
            'Dana tabungan tidak cukup. Tersisa '
            '${formatRupiah(available)}.',
          );
        }
      }

      if (id == null) {
        final baru = _uuid.v4();
        await _db
            .into(_db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: baru,
                tipe: tipe,
                nominal: nominal,
                walletId: Value(walletId),
                goalId: Value(goalId),
                categoryId: categoryId,
                catatan: Value(catatan),
                terjadiPada: time,
                sumber: Value(sumber),
                dibuatPada: now,
                diubahPada: now,
              ),
            );
        return baru;
      }

      await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          tipe: Value(tipe),
          nominal: Value(nominal),
          walletId: Value(walletId),
          goalId: Value(goalId),
          categoryId: Value(categoryId),
          catatan: Value(catatan),
          terjadiPada: Value(time),
          diubahPada: Value(now),
        ),
      );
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
  COALESCE((SELECT SUM(nominal) FROM saving_contributions
      WHERE goal_id = ? AND dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(nominal) FROM transactions
      WHERE goal_id = ? AND tipe = 'pengeluaran' AND dihapus_pada IS NULL
        AND (? IS NULL OR id <> ?)), 0)
  AS tersedia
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
    return results.read<int>('tersedia');
  }

  Future<void> delete(String id) async {
    LogDebug.instance.info('[aksi] hapus transaksi.');
    final now = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(dihapusPada: Value(now), diubahPada: Value(now)),
    );
  }

  Future<String> saveTransfer({
    String? id,
    required String dariWalletId,
    required String keWalletId,
    required int nominal,
    String? catatan,
    required DateTime terjadiPada,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan transfer${id == null ? ' baru' : ' (ubah)'}.',
    );
    // Transfers to the same wallet do not change any balance, however
    // leaving behind two confusing lines of history. UI has rejected it;
    // checking here closes other paths (import, future code).
    if (dariWalletId == keWalletId) {
      throw ArgumentError.value(
        keWalletId,
        'keWalletId',
        'Dompet asal dan tujuan tidak boleh sama.',
      );
    }
    if (nominal <= 0) {
      throw ArgumentError.value(
        nominal,
        'nominal',
        'Nominal transfer harus lebih besar dari nol.',
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final time = terjadiPada.millisecondsSinceEpoch;

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.transfers)
          .insert(
            TransfersCompanion.insert(
              id: baru,
              dariWalletId: dariWalletId,
              keWalletId: keWalletId,
              nominal: nominal,
              catatan: Value(catatan),
              terjadiPada: time,
              dibuatPada: now,
              diubahPada: now,
            ),
          );
      return baru;
    }

    await (_db.update(_db.transfers)..where((t) => t.id.equals(id))).write(
      TransfersCompanion(
        dariWalletId: Value(dariWalletId),
        keWalletId: Value(keWalletId),
        nominal: Value(nominal),
        catatan: Value(catatan),
        terjadiPada: Value(time),
        diubahPada: Value(now),
      ),
    );
    return id;
  }

  /// The earliest transaction date is used as a sliding day limit.
  Future<DateTime?> dateEarliest() async {
    final results = await _db
        .customSelect(
          'SELECT MIN(terjadi_pada) AS awal FROM transactions WHERE dihapus_pada IS NULL',
          readsFrom: {_db.transactions},
        )
        .getSingle();
    final nilai = results.data['awal'];
    if (nilai is! int) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  /// Permanently delete all transactions (reset, not soft delete).
  Future<void> deleteAll() async {
    LogDebug.instance.info('[aksi] hapus semua transaksi.');
    await _db.delete(_db.transactions).go();
    await _db.delete(_db.transfers).go();
  }
}
