import 'dart:convert';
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
typedef WalletBalance = ({String walletId, String name, int balance});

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
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndex();
      await seedCategoryDefault(this);
    },
    onUpgrade: (m, from, to) async {
      // Version 7 converts the old Indonesian schema (v1-v6) to the English
      // schema in one transaction, including stored enum values and meta keys.
      if (from < 7) await _migrateToV7(m, from);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static const List<String> _schemaV7Tables = [
    'wallets',
    'categories',
    'saving_goals',
    'saving_contributions',
    'transactions',
    'transfers',
    'app_meta',
  ];

  /// Rebuilds every table from the legacy Indonesian schema into the v7 schema.
  ///
  /// The upgrade is atomic. Tables are renamed to `legacy_*`, fresh tables are
  /// created from the current definitions, data is copied with enum and meta
  /// translation, and the legacy tables are dropped. Invalid legacy rows are
  /// preserved in the English-named archive tables instead of aborting the
  /// upgrade.
  Future<void> _migrateToV7(Migrator m, int from) async {
    await _ensureInvalidTables();
    await _migrateLegacyInvalidTables();

    for (final table in _schemaV7Tables) {
      if (await _haveTable(table)) {
        await customStatement('ALTER TABLE $table RENAME TO legacy_$table');
      }
    }

    await m.createTable(wallets);
    await m.createTable(categories);
    await m.createTable(savingGoals);
    await m.createTable(savingContributions);
    await m.createTable(transactions);
    await m.createTable(transfers);
    await m.createTable(appMeta);

    if (await _haveTable('legacy_wallets')) {
      await _copyLegacyWallets();
    }
    if (await _haveTable('legacy_categories')) {
      await _copyLegacyCategories();
    }
    if (await _haveTable('legacy_saving_goals')) {
      await _copyLegacySavingGoals();
    }
    if (await _haveTable('legacy_saving_contributions')) {
      await _copyLegacySavingContributions();
    }
    if (await _haveTable('legacy_transactions')) {
      await _copyLegacyTransactions();
    }
    if (await _haveTable('legacy_transfers')) {
      await _copyLegacyTransfers();
    }
    if (await _haveTable('legacy_app_meta')) {
      await _copyLegacyAppMeta();
    }

    for (final table in const [
      'transactions',
      'transfers',
      'saving_contributions',
      'saving_goals',
      'categories',
      'wallets',
      'app_meta',
    ]) {
      await _dropLegacy(table);
    }
    await customStatement('DROP TABLE IF EXISTS transactions_tidak_sah');
    await customStatement('DROP TABLE IF EXISTS transfers_tidak_sah');

    if (from < 3) await addCategoryUpdateBalance(this);
    await _createIndex();
  }

  Future<void> _ensureInvalidTables() async {
    await customStatement('''
CREATE TABLE IF NOT EXISTS invalid_transactions (
  id TEXT NOT NULL PRIMARY KEY,
  reason TEXT NOT NULL,
  payload TEXT NOT NULL,
  moved_at INTEGER NOT NULL
)
''');
    await customStatement('''
CREATE TABLE IF NOT EXISTS invalid_transfers (
  id TEXT NOT NULL PRIMARY KEY,
  reason TEXT NOT NULL,
  payload TEXT NOT NULL,
  moved_at INTEGER NOT NULL
)
''');
  }

  Future<void> _migrateLegacyInvalidTables() async {
    if (await _haveTable('transactions_tidak_sah')) {
      await customStatement('''
INSERT OR REPLACE INTO invalid_transactions (id, reason, payload, moved_at)
SELECT id, alasan, muatan, dipindahkan_pada FROM transactions_tidak_sah
''');
    }
    if (await _haveTable('transfers_tidak_sah')) {
      await customStatement('''
INSERT OR REPLACE INTO invalid_transfers (id, reason, payload, moved_at)
SELECT id, alasan, muatan, dipindahkan_pada FROM transfers_tidak_sah
''');
    }
  }

  String _legacyColumn(
    Set<String> columns,
    String oldName,
    String newName,
    String fallback,
  ) {
    if (columns.contains(oldName)) return oldName;
    if (columns.contains(newName)) return newName;
    return fallback;
  }

  Future<Set<String>> _columnsOf(String table) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    return {for (final row in rows) row.read<String>('name')};
  }

  Future<void> _copyLegacyWallets() async {
    final c = await _columnsOf('legacy_wallets');
    final name = _legacyColumn(c, 'nama', 'name', "''");
    final type = _legacyColumn(c, 'tipe', 'type', "'cash'");
    final initialBalance = _legacyColumn(
      c,
      'saldo_awal',
      'initial_balance',
      '0',
    );
    final icon = _legacyColumn(c, 'ikon', 'icon', "'wallet'");
    final color = _legacyColumn(c, 'warna', 'color', '4280245582');
    final sortOrder = _legacyColumn(c, 'urutan', 'sort_order', '0');
    final archived = _legacyColumn(c, 'diarsipkan', 'archived', '0');
    final createdAt = _legacyColumn(c, 'dibuat_pada', 'created_at', '0');
    final updatedAt = _legacyColumn(c, 'diubah_pada', 'updated_at', '0');
    final deletedAt = _legacyColumn(c, 'dihapus_pada', 'deleted_at', 'NULL');
    await customStatement('''
INSERT INTO wallets (id, name, type, initial_balance, icon, color, sort_order, archived, created_at, updated_at, deleted_at)
SELECT id,
  COALESCE($name, ''),
  CASE $type WHEN 'tunai' THEN 'cash' WHEN 'lainnya' THEN 'other' ELSE $type END,
  COALESCE($initialBalance, 0),
  COALESCE($icon, 'wallet'),
  COALESCE($color, 4280245582),
  COALESCE($sortOrder, 0),
  COALESCE($archived, 0),
  COALESCE($createdAt, 0),
  COALESCE($updatedAt, 0),
  $deletedAt
FROM legacy_wallets
''');
  }

  Future<void> _copyLegacyCategories() async {
    final c = await _columnsOf('legacy_categories');
    final name = _legacyColumn(c, 'nama', 'name', "''");
    final type = _legacyColumn(c, 'tipe', 'type', "'expense'");
    final icon = _legacyColumn(c, 'ikon', 'icon', "'label'");
    final color = _legacyColumn(c, 'warna', 'color', '0');
    final sortOrder = _legacyColumn(c, 'urutan', 'sort_order', '0');
    final defaultValue = _legacyColumn(c, 'bawaan', 'default_value', '0');
    final createdAt = _legacyColumn(c, 'dibuat_pada', 'created_at', '0');
    final updatedAt = _legacyColumn(c, 'diubah_pada', 'updated_at', '0');
    final deletedAt = _legacyColumn(c, 'dihapus_pada', 'deleted_at', 'NULL');
    await customStatement('''
INSERT INTO categories (id, name, type, icon, color, sort_order, default_value, created_at, updated_at, deleted_at)
SELECT id,
  COALESCE($name, ''),
  CASE $type WHEN 'pemasukan' THEN 'income' WHEN 'pengeluaran' THEN 'expense' ELSE $type END,
  COALESCE($icon, 'label'),
  COALESCE($color, 0),
  COALESCE($sortOrder, 0),
  COALESCE($defaultValue, 0),
  COALESCE($createdAt, 0),
  COALESCE($updatedAt, 0),
  $deletedAt
FROM legacy_categories
''');
  }

  Future<void> _copyLegacySavingGoals() async {
    final c = await _columnsOf('legacy_saving_goals');
    final name = _legacyColumn(c, 'nama', 'name', "''");
    final targetAmount = _legacyColumn(
      c,
      'target_nominal',
      'target_amount',
      '0',
    );
    final deadline = _legacyColumn(c, 'tenggat', 'deadline', 'NULL');
    final icon = _legacyColumn(c, 'ikon', 'icon', "'savings'");
    final color = _legacyColumn(c, 'warna', 'color', '4280245582');
    final achievedAt = _legacyColumn(c, 'tercapai_pada', 'achieved_at', 'NULL');
    final createdAt = _legacyColumn(c, 'dibuat_pada', 'created_at', '0');
    final updatedAt = _legacyColumn(c, 'diubah_pada', 'updated_at', '0');
    final deletedAt = _legacyColumn(c, 'dihapus_pada', 'deleted_at', 'NULL');
    await customStatement('''
INSERT INTO saving_goals (id, name, target_amount, deadline, icon, color, achieved_at, created_at, updated_at, deleted_at)
SELECT id,
  COALESCE($name, ''),
  COALESCE($targetAmount, 0),
  $deadline,
  COALESCE($icon, 'savings'),
  COALESCE($color, 4280245582),
  $achievedAt,
  COALESCE($createdAt, 0),
  COALESCE($updatedAt, 0),
  $deletedAt
FROM legacy_saving_goals
''');
  }

  Future<void> _copyLegacySavingContributions() async {
    final c = await _columnsOf('legacy_saving_contributions');
    final amount = _legacyColumn(c, 'nominal', 'amount', '0');
    final note = _legacyColumn(c, 'catatan', 'note', 'NULL');
    final occurredAt = _legacyColumn(c, 'terjadi_pada', 'occurred_at', '0');
    final createdAt = _legacyColumn(c, 'dibuat_pada', 'created_at', '0');
    final updatedAt = _legacyColumn(c, 'diubah_pada', 'updated_at', '0');
    final deletedAt = _legacyColumn(c, 'dihapus_pada', 'deleted_at', 'NULL');
    final walletId = _legacyColumn(c, 'wallet_id', 'wallet_id', 'NULL');
    await customStatement('''
INSERT INTO saving_contributions (id, goal_id, wallet_id, amount, note, occurred_at, created_at, updated_at, deleted_at)
SELECT id, goal_id,
  $walletId,
  COALESCE($amount, 0),
  $note,
  COALESCE($occurredAt, 0),
  COALESCE($createdAt, 0),
  COALESCE($updatedAt, 0),
  $deletedAt
FROM legacy_saving_contributions
''');
  }

  String _legacyTransactionSource(Set<String> c) {
    final source = _legacyColumn(c, 'sumber', 'source', "'manual'");
    return "CASE $source WHEN 'suara' THEN 'voice' "
        "WHEN 'penyesuaian' THEN 'adjustment' ELSE $source END";
  }

  Future<void> _copyLegacyTransactions() async {
    final c = await _columnsOf('legacy_transactions');
    final rawType = _legacyColumn(c, 'tipe', 'type', "'expense'");
    final type =
        "CASE $rawType WHEN 'pemasukan' THEN 'income' "
        "WHEN 'pengeluaran' THEN 'expense' ELSE $rawType END";
    final amount = _legacyColumn(c, 'nominal', 'amount', '0');
    final walletId = _legacyColumn(c, 'wallet_id', 'wallet_id', 'NULL');
    final goalId = _legacyColumn(c, 'goal_id', 'goal_id', 'NULL');
    final categoryId = _legacyColumn(c, 'category_id', 'category_id', "''");
    final note = _legacyColumn(c, 'catatan', 'note', 'NULL');
    final occurredAt = _legacyColumn(c, 'terjadi_pada', 'occurred_at', '0');
    final createdAt = _legacyColumn(c, 'dibuat_pada', 'created_at', '0');
    final updatedAt = _legacyColumn(c, 'diubah_pada', 'updated_at', '0');
    final deletedAt = _legacyColumn(c, 'dihapus_pada', 'deleted_at', 'NULL');
    final source = _legacyTransactionSource(c);

    final categoryName = await _haveTable('legacy_categories')
        ? _legacyColumn(
            await _columnsOf('legacy_categories'),
            'nama',
            'name',
            "'name'",
          )
        : null;
    final sourceWithAdjustment = categoryName == null
        ? source
        : "CASE WHEN $categoryId IN (SELECT id FROM legacy_categories WHERE $categoryName = 'Update Saldo') "
              "THEN 'adjustment' ELSE $source END";

    const staging = '''
CREATE TEMP TABLE IF NOT EXISTS legacy_transaction_staging AS
SELECT
  id AS id,
  {type} AS type,
  {amount} AS amount,
  {walletId} AS wallet_id,
  {goalId} AS goal_id,
  {categoryId} AS category_id,
  {note} AS note,
  {occurredAt} AS occurred_at,
  {source} AS source,
  {createdAt} AS created_at,
  {updatedAt} AS updated_at,
  {deletedAt} AS deleted_at
FROM legacy_transactions
''';
    await customStatement('DROP TABLE IF EXISTS legacy_transaction_staging');
    await customStatement(
      staging
          .replaceFirst('{type}', type)
          .replaceFirst('{amount}', amount)
          .replaceFirst('{walletId}', walletId)
          .replaceFirst('{goalId}', goalId)
          .replaceFirst('{categoryId}', categoryId)
          .replaceFirst('{note}', note)
          .replaceFirst('{occurredAt}', occurredAt)
          .replaceFirst('{source}', sourceWithAdjustment)
          .replaceFirst('{createdAt}', createdAt)
          .replaceFirst('{updatedAt}', updatedAt)
          .replaceFirst('{deletedAt}', deletedAt),
    );

    final now = DateTime.now().millisecondsSinceEpoch;
    await customStatement('''
INSERT OR REPLACE INTO invalid_transactions (id, reason, payload, moved_at)
SELECT id,
  CASE
    WHEN type NOT IN ('income', 'expense') THEN 'unknown transaction type'
    WHEN amount <= 0 THEN 'invalid transaction amount'
    ELSE 'invalid transaction source'
  END,
  'type=' || COALESCE(type, '') || ';amount=' || CAST(COALESCE(amount, 0) AS TEXT) ||
  ';wallet=' || COALESCE(wallet_id, '') || ';goal=' || COALESCE(goal_id, '') ||
  ';category=' || COALESCE(category_id, '') || ';occurred_at=' || CAST(COALESCE(occurred_at, 0) AS TEXT),
  $now
FROM legacy_transaction_staging
WHERE NOT (
  amount > 0 AND type IN ('income', 'expense') AND
  ((wallet_id IS NOT NULL AND goal_id IS NULL) OR (wallet_id IS NULL AND goal_id IS NOT NULL)) AND
  (type <> 'income' OR wallet_id IS NOT NULL)
)
''');
    await customStatement('''
INSERT INTO transactions (id, type, amount, wallet_id, goal_id, category_id, note, occurred_at, source, created_at, updated_at, deleted_at)
SELECT id, type, amount, wallet_id, goal_id, category_id, note, occurred_at, source, created_at, updated_at, deleted_at
FROM legacy_transaction_staging
WHERE
  amount > 0 AND type IN ('income', 'expense') AND
  ((wallet_id IS NOT NULL AND goal_id IS NULL) OR (wallet_id IS NULL AND goal_id IS NOT NULL)) AND
  (type <> 'income' OR wallet_id IS NOT NULL)
''');
    await customStatement('DROP TABLE IF EXISTS legacy_transaction_staging');
  }

  Future<void> _copyLegacyTransfers() async {
    final c = await _columnsOf('legacy_transfers');
    final fromWalletId = _legacyColumn(
      c,
      'dari_wallet_id',
      'from_wallet_id',
      "''",
    );
    final toWalletId = _legacyColumn(c, 'ke_wallet_id', 'to_wallet_id', "''");
    final amount = _legacyColumn(c, 'nominal', 'amount', '0');
    final note = _legacyColumn(c, 'catatan', 'note', 'NULL');
    final occurredAt = _legacyColumn(c, 'terjadi_pada', 'occurred_at', '0');
    final createdAt = _legacyColumn(c, 'dibuat_pada', 'created_at', '0');
    final updatedAt = _legacyColumn(c, 'diubah_pada', 'updated_at', '0');
    final deletedAt = _legacyColumn(c, 'dihapus_pada', 'deleted_at', 'NULL');

    await customStatement('DROP TABLE IF EXISTS legacy_transfer_staging');
    await customStatement('''
CREATE TEMP TABLE legacy_transfer_staging AS
SELECT
  id AS id,
  $fromWalletId AS from_wallet_id,
  $toWalletId AS to_wallet_id,
  COALESCE($amount, 0) AS amount,
  $note AS note,
  COALESCE($occurredAt, 0) AS occurred_at,
  COALESCE($createdAt, 0) AS created_at,
  COALESCE($updatedAt, 0) AS updated_at,
  $deletedAt AS deleted_at
FROM legacy_transfers
''');

    final now = DateTime.now().millisecondsSinceEpoch;
    await customStatement('''
INSERT OR REPLACE INTO invalid_transfers (id, reason, payload, moved_at)
SELECT id,
  CASE WHEN amount <= 0 THEN 'invalid transfer amount' ELSE 'same source and destination wallet' END,
  'from=' || COALESCE(from_wallet_id, '') || ';to=' || COALESCE(to_wallet_id, '') ||
  ';amount=' || CAST(amount AS TEXT) || ';occurred_at=' || CAST(occurred_at AS TEXT),
  $now
FROM legacy_transfer_staging
WHERE amount <= 0 OR from_wallet_id = to_wallet_id
''');
    await customStatement('''
INSERT INTO transfers (id, from_wallet_id, to_wallet_id, amount, note, occurred_at, created_at, updated_at, deleted_at)
SELECT id, from_wallet_id, to_wallet_id, amount, note, occurred_at, created_at, updated_at, deleted_at
FROM legacy_transfer_staging
WHERE amount > 0 AND from_wallet_id <> to_wallet_id
''');
    await customStatement('DROP TABLE IF EXISTS legacy_transfer_staging');
  }

  static String _mapMetaKey(String oldKey) => switch (oldKey) {
    'tema' => 'theme',
    'biometrik_aktif' => 'biometric_active',
    'auto_lock_detik' => 'auto_lock_seconds',
    'onboarding_selesai' => 'onboarding_done',
    'izin_diminta' => 'permission_requested',
    'pengingat_aktif' => 'reminder_active',
    'pengingat_jam' => 'reminder_hour',
    'pengingat_menit' => 'reminder_minute',
    'pengingat_pesan' => 'reminder_message',
    'pengingat_daftar_v1' => 'reminder_list_v1',
    'ringkasan_malam_aktif' => 'nightly_summary_active',
    'ringkasan_malam_jam' => 'nightly_summary_hour',
    'ringkasan_malam_menit' => 'nightly_summary_minute',
    'backup_terakhir' => 'backup_last',
    'backup_sidik_v1' => 'backup_fingerprint_v1',
    'backup_gagal_v1' => 'backup_failed_v1',
    'sumber_ai_v1' => 'ai_sources_v1',
    'saldo_tersembunyi' => 'balance_hidden',
    'sertakan_target_di_total' => 'include_targets_in_total',
    'privasi_asisten_v1' => 'assistant_privacy_v1',
    'baca_bank_aktif' => 'read_bank_active',
    'debug_aktif' => 'debug_active',
    _ => oldKey,
  };

  static String _mapMetaValue(String key, String value) {
    switch (key) {
      case 'theme':
        return switch (value) {
          'gelap' => 'dark',
          'terang' => 'light',
          'sistem' => 'system',
          _ => value,
        };
      case 'reminder_list_v1':
        return _mapJsonListKeys(value, const {
          'jam': 'hour',
          'menit': 'minute',
          'pesan': 'message',
          'aktif': 'active',
        });
      case 'ai_sources_v1':
        return _mapJsonListKeys(value, const {
          'penyedia': 'provider',
          'aktif': 'active',
        });
      case 'backup_failed_v1':
        return _mapJsonMapKeys(value, const {
          'pesan': 'message',
          'waktu': 'time',
        });
      default:
        return value;
    }
  }

  static String _mapJsonListKeys(String raw, Map<String, String> keys) {
    try {
      final data = jsonDecode(raw);
      if (data is! List) return raw;
      final mapped = [
        for (final item in data)
          if (item is Map)
            {
              for (final entry in item.entries)
                keys[entry.key] ?? entry.key.toString(): entry.value,
            }
          else
            item,
      ];
      return jsonEncode(mapped);
    } on FormatException {
      return raw;
    }
  }

  static String _mapJsonMapKeys(String raw, Map<String, String> keys) {
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return raw;
      final mapped = {
        for (final entry in data.entries)
          keys[entry.key] ?? entry.key.toString(): entry.value,
      };
      return jsonEncode(mapped);
    } on FormatException {
      return raw;
    }
  }

  Future<void> _copyLegacyAppMeta() async {
    final c = await _columnsOf('legacy_app_meta');
    final keyColumn = _legacyColumn(c, 'kunci', 'key', 'kunci');
    final valueColumn = _legacyColumn(c, 'nilai', 'value', 'nilai');
    final rows = await customSelect(
      'SELECT $keyColumn AS key, $valueColumn AS value FROM legacy_app_meta',
    ).get();
    for (final row in rows) {
      final oldKey = row.read<String>('key');
      final oldValue = row.read<String>('value');
      final key = _mapMetaKey(oldKey);
      final value = _mapMetaValue(key, oldValue);
      await customStatement(
        'INSERT OR REPLACE INTO app_meta (key, value) VALUES (?, ?)',
        [key, value],
      );
    }
  }

  Future<void> _dropLegacy(String name) async {
    final legacy = 'legacy_$name';
    if (await _haveTable(legacy)) {
      await customStatement('DROP TABLE $legacy');
    }
  }

  Future<void> _createIndex() async {
    const indexes = [
      'CREATE INDEX IF NOT EXISTS idx_transactions_occurred_at ON transactions (occurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_transactions_wallet_occurred_at ON transactions (wallet_id, occurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_transactions_category ON transactions (category_id)',
      'CREATE INDEX IF NOT EXISTS idx_transactions_type_occurred_at ON transactions (type, occurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_transfers_occurred_at ON transfers (occurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_saving_contributions_goal ON saving_contributions (goal_id)',
    ];
    for (final sql in indexes) {
      await customStatement(sql);
    }
  }

  /// Whether this table exists in the file being migrated.
  Future<bool> _haveTable(String name) async {
    final results = await customSelect(
      "SELECT 1 AS present FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable<String>(name)],
    ).getSingleOrNull();
    return results != null;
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
  w.name AS name,
  w.initial_balance
  + COALESCE(tx.total, 0)
  + COALESCE(tm.total, 0)
  - COALESCE(tk.total, 0)
  - COALESCE(sc.total, 0)
  AS balance
FROM wallets w
LEFT JOIN (
  SELECT wallet_id,
         SUM(CASE type
               WHEN 'income' THEN amount
               WHEN 'expense' THEN -amount
               ELSE 0
             END) AS total
  FROM transactions
  WHERE deleted_at IS NULL
  GROUP BY wallet_id
) tx ON tx.wallet_id = w.id
LEFT JOIN (
  SELECT to_wallet_id AS wallet_id, SUM(amount) AS total
  FROM transfers
  WHERE deleted_at IS NULL
  GROUP BY to_wallet_id
) tm ON tm.wallet_id = w.id
LEFT JOIN (
  SELECT from_wallet_id AS wallet_id, SUM(amount) AS total
  FROM transfers
  WHERE deleted_at IS NULL
  GROUP BY from_wallet_id
) tk ON tk.wallet_id = w.id
LEFT JOIN (
  SELECT wallet_id, SUM(amount) AS total
  FROM saving_contributions
  WHERE deleted_at IS NULL AND wallet_id IS NOT NULL
  GROUP BY wallet_id
) sc ON sc.wallet_id = w.id
WHERE w.deleted_at IS NULL AND w.archived = 0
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
              name: r.read<String>('name'),
              balance: r.read<int>('balance'),
            ),
          )
          .toList(),
    );
  }

  Future<int> balanceWallet(String walletId) async {
    final results = await customSelect(
      'SELECT COALESCE(balance, 0) AS balance FROM ($_sqlBalanceWallet) WHERE wallet_id = ?',
      variables: [Variable<String>(walletId)],
      readsFrom: {wallets, transactions, transfers, savingContributions},
    ).getSingleOrNull();
    return results?.read<int>('balance') ?? 0;
  }

  Future<String?> readMeta(String key) async {
    final row = await (select(
      appMeta,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeMeta(String key, String value) {
    return into(
      appMeta,
    ).insertOnConflictUpdate(AppMetaCompanion.insert(key: key, value: value));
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
  COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS inflow,
  COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS outflow
FROM transactions
WHERE deleted_at IS NULL
  AND source != 'adjustment'
  AND occurred_at BETWEEN ? AND ?
''',
      variables: [Variable<int>(start), Variable<int>(end)],
      readsFrom: {transactions},
    ).watchSingle().map(
      (r) => (inflow: r.read<int>('inflow'), outflow: r.read<int>('outflow')),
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
/// usual: `journal_mode` and `synchronous` can be checked for real.
///
/// WAL separates readers from writers: streams that watch tables no longer exist
/// wait for the commit to complete, and one commit does not require two fsyncs. `NORMAL`
/// secure with WAL — transactions remain atomic; the only sacrifice is endurance
/// against power failure right after commit, not against damage
/// databases.
List<String> pragmaStart() => [
  'PRAGMA journal_mode = WAL;',
  'PRAGMA synchronous = NORMAL;',
];

/// Opens the plain SQLite database, without encryption.
///
/// The scheme is immediately probed so that an unreadable file (for example an
/// old SQLCipher database from before this branch) shows up as an obvious
/// [DatabaseException], not "file is not a database" deep in a feature query.
Future<AppDatabase> openDatabase() async {
  final dir = await getApplicationSupportDirectory();
  final file = File(p.join(dir.path, 'acisku.db'));
  final marker = File(p.join(dir.path, _nameMarkerSession));
  final alreadyAvailable = file.existsSync();
  if (alreadyAvailable) {
    // Plain SQLite files always start with this 16-byte header. An old SQLCipher
    // file (or a corrupted file) does not, so reject it before Drift opens the
    // connection — otherwise an invalid file can hang the background open path.
    try {
      final reader = await file.open(mode: FileMode.read);
      try {
        final header = await reader.read(16);
        if (header.length != 16 ||
            String.fromCharCodes(header) != 'SQLite format 3\u0000') {
          throw const DatabaseException();
        }
      } finally {
        await reader.close();
      }
    } on DatabaseException {
      rethrow;
    } on Object {
      throw const DatabaseException();
    }
  }
  // A remaining marker means the previous session was not closed
  // neatly: the process is killed, the application crashes, or the device shuts down. Just
  // in that situation a integrity check is carried out, because of that check
  // reads the entire file and doesn't need to be paid every time the application is opened.
  final necessaryChecked = alreadyAvailable && marker.existsSync();

  // Plain SQLite opens fast enough on the main isolate; keeping it here avoids
  // spawning a background isolate on every app start and lets setup errors
  // (for example an old encrypted file) propagate to the recovery screen.
  final db = AppDatabase(
    NativeDatabase(
      file,
      setup: (db) {
        for (final sql in pragmaStart()) {
          db.execute(sql);
        }
        db.select('SELECT count(*) FROM sqlite_master;');
      },
    ),
  );

  try {
    await db.customSelect('SELECT count(*) FROM sqlite_master;').get();
  } on Object {
    await db.close();
    // An old encrypted file cannot be read by plain SQLite. Data is not
    // deleted: users can still restore from backup.
    if (alreadyAvailable) throw const DatabaseException();
    rethrow;
  }

  if (necessaryChecked) {
    try {
      await makeSureDatabaseIntact(db);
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
const String _nameMarkerSession = 'session.running';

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
Future<void> makeSureDatabaseIntact(AppDatabase db) async {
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
/// line per issue otherwise. Separated from [makeSureDatabaseIntact] so that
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
/// Used when the local data must be removed completely, for example when
/// resetting from an unreadable database.
Future<void> deleteFileDatabase() async {
  final dir = await getApplicationSupportDirectory();
  for (final name in _fileDatabase) {
    final file = File(p.join(dir.path, name));
    if (!file.existsSync()) continue;
    try {
      await file.delete();
    } on FileSystemException {
      // File locked another process: leave it, the caller continues
      // because the key is no longer there and the contents are no longer readable.
    }
  }
}
