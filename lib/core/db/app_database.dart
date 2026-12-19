import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../errors/failure.dart';
import 'seed.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// One wallet balance. Transfers and savings contributions are taken into account.
typedef WalletBalance = ({String walletId, String nama, int balance});

@DriftDatabase(
  tables: [
    Wallets,
    Categories,
    Transactions,
    Transfers,
    SavingGoals,
    SavingContributions,
    AppMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// In-memory database without encryption, for unit testing only.
  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndex();
      await seedCategoryDefault(this);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // Version 2: `saving_contributions.wallet_id` may be empty to allow funds
        // can be added without reducing the wallet balance. Drift remake
        // the table then copies all the old rows as is.
        await m.alterTable(TableMigration(savingContributions));
      }
      if (from < 3) {
        // Version 3: "Balance Update" category for wallet balance adjustments.
        // Old installations are already filled with the previous version's default categories, so
        // without this step the category would never appear.
        await addCategoryUpdateBalance(this);
      }
      if (from < 5) {
        // Versions 4 + 5 were rebuilt together, as both hit the table
        // the same: v4 installs `CHECK` nominal/type, v5 allows source
        // funds in the form of savings (`goal_id`) while requiring exactly one
        // source. Two sequential `alterTable` steps will copy the column
        // `goal_id` which doesn't exist in the old table and failed the migration.
        //
        // `newColumns` tells drift that `goal_id` doesn't exist yet, so
        // That column is not SELECTed from the old table.
        //
        // Table copying will fail completely if one old row breaks
        // `CHECK` — the application cannot be opened at all. Lines like that
        // (zero/negative nominal, foreign type, transfer to own wallet) no
        // it is possible to create any version of the UI; if there is, it is **moved to the table
        // archive** first: not deleted, and nominally not "repaired",
        // because making up money figures is worse than saving them
        // are in places that are not counted.
        await _archiveRowNotSah();
        final haveTransaction = await _haveTable('transactions');
        final haveTransfer = await _haveTable('transfers');
        if (haveTransaction) {
          await m.alterTable(
            TableMigration(transactions, newColumns: [transactions.goalId]),
          );
        }
        if (haveTransfer) {
          await m.alterTable(TableMigration(transfers));
        }
        // The table is recreated; the index is confirmed to exist again.
        if (haveTransaction && haveTransfer) await _createIndex();
      }
      if (from < 6) {
        // Version 6: wallet balance adjustment marked as source
        // `penyesuaian`. Old rows are identified by their category, so that the report
        // Those who have already loaded it will also clean it without deleting the data.
        //
        // Older databases may not have these tables/columns (migration fixture v1
        // only builds part of the schema), so its existence is checked first.
        final haveCategory = await _haveTable('categories');
        final haveTransaction = await _haveTable('transactions');
        if (haveCategory && haveTransaction) {
          final column = await customSelect('PRAGMA table_info(transactions)')
              .get();
          final haveSource = column.any(
            (b) => b.read<String>('name') == 'sumber',
          );
          if (haveSource) {
            await customStatement('''
UPDATE transactions SET sumber = 'penyesuaian'
WHERE category_id IN (
  SELECT id FROM categories WHERE nama = 'Update Saldo'
)
''');
          }
        }
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createIndex() async {
    const index = [
      'CREATE INDEX IF NOT EXISTS idx_tx_tanggal ON transactions (terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_tx_wallet ON transactions (wallet_id, terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_tx_kategori ON transactions (category_id)',
      'CREATE INDEX IF NOT EXISTS idx_tx_tipe_tanggal ON transactions (tipe, terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_transfer_tanggal ON transfers (terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_kontribusi_goal ON saving_contributions (goal_id)',
    ];
    for (final sql in index) {
      await customStatement(sql);
    }
  }

  /// Whether this table exists in the file being migrated.
  ///
  /// Used v4 migration: old incomplete files (i.e. created early version
  /// then disconnect) should not cause the application to fail to open just because
  /// `UPDATE` targets a non-existent table.
  Future<bool> _haveTable(String nama) async {
    final results = await customSelect(
      "SELECT 1 AS ada FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable<String>(nama)],
    ).getSingleOrNull();
    return results != null;
  }

  /// Move impossible rows to the archive table before the table is built
  /// reworked for version 4.
  ///
  /// Archive tables intentionally do not participate in the drift scheme: they only appear on devices
  /// actually got a broken line, never read the application, and no
  /// take the backup. It contains enough to check what was thrown (id, reason,
  /// and its importance as a text).
  Future<void> _archiveRowNotSah() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    const archive =
        'CREATE TABLE IF NOT EXISTS %s_tidak_sah (\n'
        '  id TEXT NOT NULL PRIMARY KEY,\n'
        '  alasan TEXT NOT NULL,\n'
        '  muatan TEXT NOT NULL,\n'
        '  dipindahkan_pada INTEGER NOT NULL\n'
        ')';

    if (await _haveTable('transactions')) {
      await customStatement(archive.replaceFirst('%s', 'transactions'));
      await customStatement('''
INSERT OR REPLACE INTO transactions_tidak_sah
  (id, alasan, muatan, dipindahkan_pada)
SELECT id,
       CASE WHEN nominal <= 0 THEN 'nominal tidak sah'
            ELSE 'jenis tidak dikenal' END,
       'tipe=' || tipe || ';nominal=' || CAST(nominal AS TEXT) ||
       ';wallet=' || wallet_id || ';kategori=' || category_id ||
       ';waktu=' || CAST(terjadi_pada AS TEXT),
       $now
FROM transactions
WHERE nominal <= 0 OR tipe NOT IN ('pemasukan', 'pengeluaran')
''');
      await customStatement(
        'DELETE FROM transactions WHERE nominal <= 0 OR tipe NOT IN '
        "('pemasukan', 'pengeluaran')",
      );
    }

    if (await _haveTable('transfers')) {
      await customStatement(archive.replaceFirst('%s', 'transfers'));
      await customStatement('''
INSERT OR REPLACE INTO transfers_tidak_sah
  (id, alasan, muatan, dipindahkan_pada)
SELECT id,
       CASE WHEN nominal <= 0 THEN 'nominal tidak sah'
            ELSE 'dompet asal sama dengan tujuan' END,
       'dari=' || dari_wallet_id || ';ke=' || ke_wallet_id ||
       ';nominal=' || CAST(nominal AS TEXT) ||
       ';waktu=' || CAST(terjadi_pada AS TEXT),
       $now
FROM transfers
WHERE nominal <= 0 OR dari_wallet_id = ke_wallet_id
''');
      await customStatement(
        'DELETE FROM transfers WHERE nominal <= 0 OR '
        'dari_wallet_id = ke_wallet_id',
      );
    }
  }

  /// The undeleted and unarchived balance of each wallet.
  ///
  /// Each source is aggregated once per wallet via `GROUP BY` in the subquery,
  /// then merged with `LEFT JOIN`. Previous versions used five subqueries
  /// correlated, so each wallet triggers five full scans: its cost
  /// grows in proportion to the number of wallets times the number of transactions, and this query
  /// rerun every time the stream balance changes.
  static const String _sqlBalanceWallet = '''
SELECT
  w.id AS wallet_id,
  w.nama AS nama,
  w.saldo_awal
  + COALESCE(tx.total, 0)
  + COALESCE(tm.total, 0)
  - COALESCE(tk.total, 0)
  - COALESCE(sc.total, 0)
  AS saldo
FROM wallets w
LEFT JOIN (
  SELECT wallet_id,
         SUM(CASE tipe
               WHEN 'pemasukan' THEN nominal
               WHEN 'pengeluaran' THEN -nominal
               ELSE 0
             END) AS total
  FROM transactions
  WHERE dihapus_pada IS NULL
  GROUP BY wallet_id
) tx ON tx.wallet_id = w.id
LEFT JOIN (
  SELECT ke_wallet_id AS wallet_id, SUM(nominal) AS total
  FROM transfers
  WHERE dihapus_pada IS NULL
  GROUP BY ke_wallet_id
) tm ON tm.wallet_id = w.id
LEFT JOIN (
  SELECT dari_wallet_id AS wallet_id, SUM(nominal) AS total
  FROM transfers
  WHERE dihapus_pada IS NULL
  GROUP BY dari_wallet_id
) tk ON tk.wallet_id = w.id
LEFT JOIN (
  SELECT wallet_id, SUM(nominal) AS total
  FROM saving_contributions
  WHERE dihapus_pada IS NULL AND wallet_id IS NOT NULL
  GROUP BY wallet_id
) sc ON sc.wallet_id = w.id
WHERE w.dihapus_pada IS NULL AND w.diarsipkan = 0
''';

  Stream<List<WalletBalance>> watchBalanceAll() {
    return customSelect(
      _sqlBalanceWallet,
      readsFrom: {wallets, transactions, transfers, savingContributions},
    ).watch().map(
      (row) => row
          .map(
            (r) => (
              walletId: r.read<String>('wallet_id'),
              nama: r.read<String>('nama'),
              balance: r.read<int>('saldo'),
            ),
          )
          .toList(),
    );
  }

  Future<int> balanceWallet(String walletId) async {
    final results = await customSelect(
      'SELECT COALESCE(saldo, 0) AS saldo FROM ($_sqlBalanceWallet) WHERE wallet_id = ?',
      variables: [Variable<String>(walletId)],
      readsFrom: {wallets, transactions, transfers, savingContributions},
    ).getSingleOrNull();
    return results?.read<int>('saldo') ?? 0;
  }

  Future<String?> readMeta(String kunci) async {
    final row = await (select(
      appMeta,
    )..where((t) => t.kunci.equals(kunci))).getSingleOrNull();
    return row?.nilai;
  }

  Future<void> writeMeta(String kunci, String nilai) {
    return into(appMeta).insertOnConflictUpdate(
      AppMetaCompanion.insert(kunci: kunci, nilai: nilai),
    );
  }

  /// Income and expenditure on a local day, reactive to
  /// transaction table changes.
  Stream<({int inflow, int outflow})> watchSummaryDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day).millisecondsSinceEpoch;
    final end = DateTime(
      day.year,
      day.month,
      day.day,
      23,
      59,
      59,
      999,
    ).millisecondsSinceEpoch;

    return customSelect(
      '''
SELECT
  COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS masuk,
  COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS keluar
FROM transactions
WHERE dihapus_pada IS NULL
  AND sumber != 'penyesuaian'
  AND terjadi_pada BETWEEN ? AND ?
''',
      variables: [Variable<int>(start), Variable<int>(end)],
      readsFrom: {transactions},
    ).watchSingle().map(
      (r) => (inflow: r.read<int>('masuk'), outflow: r.read<int>('keluar')),
    );
  }

  /// A sign that the report figures need to be recalculated.
  ///
  /// The report is calculated via several aggregate queries in one go, so the numbers
  /// does not change when there is a new transaction. This stream is simply informative
  /// that the report source table changed; the value deliberately continues to rise so that
  /// users are still recalculated even if the aggregate results happen to be the same
  /// (i.e. amount changed on the same day).
  Stream<int> watchRevisionReport() {
    var revision = 0;
    return customSelect(
      'SELECT 1 AS x',
      readsFrom: {transactions, categories},
    ).watch().map((_) => revision++);
  }

  /// Emptying an entire data table in **one** transaction.
  ///
  /// The order follows the foreign key: child first, parent last. Worn
  /// "Reset all records" (fixed PIN). Previously the Settings screen runs
  /// seven separate `delete`, so the process dies between steps
  /// leaving the deposit wiped while the transaction is still there — the balance
  /// Wallet goes wrong permanently with no way to recover other than restoring backup.
  Future<void> deleteEntireData() {
    return transaction(() async {
      await delete(savingContributions).go();
      await delete(transactions).go();
      await delete(transfers).go();
      await delete(savingGoals).go();
      await delete(categories).go();
      await delete(wallets).go();
      await delete(appMeta).go();
    });
  }
}

/// The PRAGMAs are installed on each new connection, in this order.
///
/// Separated from opening the database so that the layout can be tested against the database
/// usual: `PRAGMA key` ignored SQLite without SQLCipher, while influence
/// `journal_mode` and `synchronous` can be checked for real.
///
/// WAL separates readers from writers: streams that watch tables no longer exist
/// wait for the commit to complete, and one commit does not require two fsyncs. `NORMAL`
/// secure with WAL — transactions remain atomic; the only sacrifice is endurance
/// against power failure right after commit, not against damage
/// databases. `cipher_memory_security` prevents keys and residual pages from being left behind
/// in memory after use.
List<String> pragmaStart(String pragmaKey) => [
  'PRAGMA key = $pragmaKey;',
  'PRAGMA cipher_memory_security = ON;',
  'PRAGMA journal_mode = WAL;',
  'PRAGMA synchronous = NORMAL;',
];

/// Opens SQLCipher encrypted database.
/// [pragmaKey] must be of the form `x'<hex 32 byte>'` of `KeyManager`.
///
/// Incorrect keys are not rejected by `PRAGMA key`; The new SQLCipher failed when
/// first page read. Therefore, the scheme is immediately probed here so that
/// the failure shows up as an obvious [DatabaseException], doesn't it
/// "file is not a database" deep in the feature query.
Future<AppDatabase> openDatabaseEncrypted({required String pragmaKey}) async {
  final dir = await getApplicationSupportDirectory();
  final file = File(p.join(dir.path, 'acisku.db'));
  final marker = File(p.join(dir.path, _nameMarkerSession));
  final alreadyAvailable = file.existsSync();
  // A remaining marker means the previous session was not closed
  // neatly: the process is killed, the application crashes, or the device shuts down. Just
  // in that situation a integrity check is carried out, because of that check
  // reads the entire file and doesn't need to be paid every time the application is opened.
  final necessaryChecked = alreadyAvailable && marker.existsSync();

  final db = AppDatabase(
    NativeDatabase.createInBackground(
      file,
      setup: (db) {
        for (final sql in pragmaStart(pragmaKey)) {
          db.execute(sql);
        }
        db.select('SELECT count(*) FROM sqlite_master;');
      },
    ),
  );

  try {
    await db.customSelect('SELECT count(*) FROM sqlite_master;').get();
  } on SqliteException {
    await db.close();
    // An old file with a new key means the key in Keystore is lost. Data
    // not deleted: users can still restore from backup.
    if (alreadyAvailable) throw const DatabaseException();
    rethrow;
  }

  if (necessaryChecked) {
    try {
      await makesureDatabaseIntact(db);
    } on DatabaseBrokenFailure {
      await db.close();
      rethrow;
    }
  }

  // Bookmarks are written after the check passes, and are deleted when databased
  // closed neatly. These files are cheap: one small write per open.
  try {
    await marker.writeAsString(DateTime.now().toIso8601String(), flush: true);
  } on FileSystemException {
    // Without markers, integrity checks are simply missed — not failed
    // which is worth blocking the app from opening.
  }

  return db;
}

/// Name of the current session marker file.
const String _nameMarkerSession = 'sesi.berjalan';

/// Closes the database while deleting session markers.
///
/// Must be used instead of `db.close()` directly: trailing marker
/// make the next opening run an integrity check.
Future<void> closeDatabase(AppDatabase db) async {
  try {
    await db.close();
  } on Object {
    // Connections that have already been closed (e.g. data reset closes them first) do not
    // may throw from `onDispose`: error there hanging dump
    // the provider that triggered it.
  }
  try {
    final dir = await getApplicationSupportDirectory();
    final marker = File(p.join(dir.path, _nameMarkerSession));
    if (marker.existsSync()) await marker.delete();
  } on Object {
    // Failing to remove the marker only means the integrity check has failed
    // at the next opening. No data is threatened.
  }
}

/// Throws [DatabaseCorruptedFailure] when the database page is inconsistent.
///
/// It's only called after a session that isn't closed neatly, so it doesn't cost anything
/// paid at normal opening. Without this check, the files are damaged
/// just caught deep in the features screen — as an error with no explanation and
/// without recovery suggestions.
Future<void> makesureDatabaseIntact(AppDatabase db) async {
  final List<String> results;
  try {
    final row = await db.customSelect('PRAGMA integrity_check').get();
    results = [for (final b in row) b.read<String>(b.data.keys.first)];
  } on Object {
    // Self-check query failed: file could not be read as
    // legitimate SQLite database.
    throw const DatabaseBrokenFailure();
  }

  if (integrityIntact(results)) return;
  throw const DatabaseBrokenFailure();
}

/// `true` if the output `PRAGMA integrity_check` states the database is healthy.
///
/// SQLite replies with one line `ok` for a healthy database, and one
/// line per issue otherwise. Separated from [make sureDatabase is Intact] so that
/// reading the results can be tested without damaging the database.
bool integrityIntact(List<String> results) =>
    results.length == 1 && results.single.trim() == 'ok';

/// The name of the database file along with the journal and session tags.
const List<String> _fileDatabase = [
  'acisku.db',
  'acisku.db-wal',
  'acisku.db-shm',
  _nameMarkerSession,
];

/// Removes the local database from storage.
///
/// Required to be used when the database key is also deleted: files left behind are not
/// will never be able to be opened again — the new key is different — and the app only
/// will fail to open the database every time it is run.
Future<void> deleteFileDatabase() async {
  final dir = await getApplicationSupportDirectory();
  for (final nama in _fileDatabase) {
    final file = File(p.join(dir.path, nama));
    if (!file.existsSync()) continue;
    try {
      await file.delete();
    } on FileSystemException {
      // File locked another process: leave it, the caller continues
      // because the key is no longer there and the contents are no longer readable.
    }
  }
}
