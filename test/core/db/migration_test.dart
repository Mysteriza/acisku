import 'dart:convert';

import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/seed.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Creates the legacy Indonesian schema used through version 6.
void createLegacySchema(
  Database raw, {
  bool withTransactions = true,
  bool withTransfers = true,
  bool withMeta = true,
  bool withGoalId = false,
}) {
  raw.execute('''
    CREATE TABLE wallets (
      id TEXT NOT NULL PRIMARY KEY,
      nama TEXT NOT NULL,
      tipe TEXT NOT NULL DEFAULT 'tunai',
      saldo_awal INTEGER NOT NULL DEFAULT 0,
      ikon TEXT NOT NULL DEFAULT 'wallet',
      warna INTEGER NOT NULL DEFAULT 4280245582,
      urutan INTEGER NOT NULL DEFAULT 0,
      diarsipkan INTEGER NOT NULL DEFAULT 0,
      dibuat_pada INTEGER NOT NULL,
      diubah_pada INTEGER NOT NULL,
      dihapus_pada INTEGER NULL
    )
  ''');
  raw.execute('''
    CREATE TABLE categories (
      id TEXT NOT NULL PRIMARY KEY,
      nama TEXT NOT NULL,
      tipe TEXT NOT NULL,
      ikon TEXT NOT NULL,
      warna INTEGER NOT NULL,
      urutan INTEGER NOT NULL DEFAULT 0,
      bawaan INTEGER NOT NULL DEFAULT 0,
      dibuat_pada INTEGER NOT NULL,
      diubah_pada INTEGER NOT NULL,
      dihapus_pada INTEGER NULL
    )
  ''');
  raw.execute('''
    CREATE TABLE saving_goals (
      id TEXT NOT NULL PRIMARY KEY,
      nama TEXT NOT NULL,
      target_nominal INTEGER NOT NULL,
      tenggat INTEGER NULL,
      ikon TEXT NOT NULL DEFAULT 'savings',
      warna INTEGER NOT NULL DEFAULT 4280245582,
      tercapai_pada INTEGER NULL,
      dibuat_pada INTEGER NOT NULL,
      diubah_pada INTEGER NOT NULL,
      dihapus_pada INTEGER NULL
    )
  ''');
  raw.execute('''
    CREATE TABLE saving_contributions (
      id TEXT NOT NULL PRIMARY KEY,
      goal_id TEXT NOT NULL REFERENCES saving_goals(id),
      wallet_id TEXT NULL REFERENCES wallets(id),
      nominal INTEGER NOT NULL,
      catatan TEXT NULL,
      terjadi_pada INTEGER NOT NULL,
      dibuat_pada INTEGER NOT NULL,
      diubah_pada INTEGER NOT NULL,
      dihapus_pada INTEGER NULL
    )
  ''');
  if (withTransactions) {
    raw.execute('''
      CREATE TABLE transactions (
        id TEXT NOT NULL PRIMARY KEY,
        tipe TEXT NOT NULL,
        nominal INTEGER NOT NULL,
        wallet_id TEXT ${withGoalId ? 'NULL' : 'NOT NULL'} REFERENCES wallets(id),
        ${withGoalId ? 'goal_id TEXT NULL REFERENCES saving_goals(id),' : ''}
        category_id TEXT NOT NULL REFERENCES categories(id),
        catatan TEXT NULL,
        terjadi_pada INTEGER NOT NULL,
        sumber TEXT NOT NULL DEFAULT 'manual',
        dibuat_pada INTEGER NOT NULL,
        diubah_pada INTEGER NOT NULL,
        dihapus_pada INTEGER NULL
      )
    ''');
  }
  if (withTransfers) {
    raw.execute('''
      CREATE TABLE transfers (
        id TEXT NOT NULL PRIMARY KEY,
        dari_wallet_id TEXT NOT NULL REFERENCES wallets(id),
        ke_wallet_id TEXT NOT NULL REFERENCES wallets(id),
        nominal INTEGER NOT NULL,
        catatan TEXT NULL,
        terjadi_pada INTEGER NOT NULL,
        dibuat_pada INTEGER NOT NULL,
        diubah_pada INTEGER NOT NULL,
        dihapus_pada INTEGER NULL
      )
    ''');
  }
  if (withMeta) {
    raw.execute('''
      CREATE TABLE app_meta (
        kunci TEXT NOT NULL PRIMARY KEY,
        nilai TEXT NOT NULL
      )
    ''');
  }
}

void main() {
  test('v1 legacy schema migrates to English schema', () async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = OFF');
    createLegacySchema(
      raw,
      withTransactions: false,
      withTransfers: false,
      withMeta: false,
    );
    // The legacy version 1 contribution table made wallet_id mandatory.
    raw.execute('''
      CREATE TABLE saving_contributions_v1 (
        id TEXT NOT NULL PRIMARY KEY,
        goal_id TEXT NOT NULL REFERENCES saving_goals(id),
        wallet_id TEXT NOT NULL REFERENCES wallets(id),
        nominal INTEGER NOT NULL,
        catatan TEXT NULL,
        terjadi_pada INTEGER NOT NULL,
        dibuat_pada INTEGER NOT NULL,
        diubah_pada INTEGER NOT NULL,
        dihapus_pada INTEGER NULL
      )
    ''');
    raw.execute(
      "INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, "
      "diubah_pada) VALUES ('k1', 'Kopi', 'pengeluaran', 'coffee', 1, 1, 1)",
    );
    raw.execute(
      "INSERT INTO wallets (id, nama, dibuat_pada, diubah_pada) "
      "VALUES ('w1', 'Tunai', 1, 1)",
    );
    raw.execute(
      "INSERT INTO saving_goals (id, nama, target_nominal, dibuat_pada, "
      "diubah_pada) VALUES ('g1', 'Liburan', 500000, 1, 1)",
    );
    raw.execute(
      "INSERT INTO saving_contributions_v1 (id, goal_id, wallet_id, nominal, "
      "terjadi_pada, dibuat_pada, diubah_pada) "
      "VALUES ('c1', 'g1', 'w1', 100000, 1, 1, 1)",
    );
    raw.execute('DROP TABLE saving_contributions');
    raw.execute(
      'ALTER TABLE saving_contributions_v1 RENAME TO saving_contributions',
    );
    raw.execute(
      'CREATE INDEX idx_kontribusi_goal ON saving_contributions (goal_id)',
    );
    raw.execute('PRAGMA user_version = 1');

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final previous = await db.select(db.savingContributions).get();
    expect(previous, hasLength(1));
    expect(previous.single.walletId, 'w1');
    expect(previous.single.amount, 100000);

    await db
        .into(db.savingContributions)
        .insert(
          SavingContributionsCompanion.insert(
            id: 'c2',
            goalId: 'g1',
            walletId: const Value(null),
            amount: 25000,
            occurredAt: 2,
            createdAt: 2,
            updatedAt: 2,
          ),
        );

    final fresh = await db.select(db.savingContributions).get();
    expect(fresh, hasLength(2));
    expect(fresh.firstWhere((b) => b.id == 'c2').walletId, isNull);

    final index = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name = 'idx_saving_contributions_goal'",
        )
        .get();
    expect(index, hasLength(1));

    final category = await db.select(db.categories).get();
    final updateBalance = category.where(
      (k) => k.name == categoryUpdateBalance,
    );
    expect(updateBalance, hasLength(2));
    expect(updateBalance.map((k) => k.type).toSet(), {
      TransactionType.expense,
      TransactionType.income,
    });
    expect(category.where((k) => k.name == 'Kopi'), hasLength(1));
    expect(
      category.firstWhere((k) => k.name == 'Kopi').type,
      TransactionType.expense,
    );

    final wallets = await db.select(db.wallets).get();
    expect(wallets.single.type, WalletType.cash);
  });

  test('v2 legacy schema adds Update Saldo once and maps types', () async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = OFF');
    createLegacySchema(raw, withTransactions: true, withGoalId: false);
    for (final (id, name, type) in [
      ('p1', 'Makan & Minum', 'pengeluaran'),
      ('p2', 'Lainnya', 'pengeluaran'),
      ('m1', 'Gaji', 'pemasukan'),
      ('m2', 'Lainnya', 'pemasukan'),
      ('k1', 'Kopi', 'pengeluaran'),
    ]) {
      raw.execute(
        'INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, '
        "diubah_pada) VALUES ('$id', '$name', '$type', 'label', 1, 1, 1)",
      );
    }
    raw.execute('PRAGMA user_version = 2');

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final category = await db.select(db.categories).get();
    final updateBalance = category.where(
      (k) => k.name == categoryUpdateBalance,
    );
    expect(updateBalance, hasLength(2));
    expect(updateBalance.map((k) => k.type).toSet(), {
      TransactionType.expense,
      TransactionType.income,
    });
    expect(category.where((k) => k.name == 'Kopi'), hasLength(1));
    expect(category.where((k) => k.name == 'Lainnya'), hasLength(2));
    expect(category, hasLength(7));
    expect(category.map((k) => k.type).toSet(), {
      TransactionType.expense,
      TransactionType.income,
    });
  });

  test('v3 legacy schema archives invalid rows in English tables', () async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = OFF');
    createLegacySchema(raw);

    for (final id in ['w1', 'w2']) {
      raw.execute(
        'INSERT INTO wallets (id, nama, dibuat_pada, diubah_pada) '
        "VALUES ('$id', 'Dompet $id', 1, 1)",
      );
    }
    raw.execute(
      "INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, "
      "diubah_pada) VALUES ('k1', 'Makan', 'pengeluaran', 'label', 1, 1, 1)",
    );
    for (final (id, type, amount) in [
      ('t-ok', 'pengeluaran', 5000),
      ('t-nol', 'pengeluaran', 0),
      ('t-minus', 'pengeluaran', -100),
      ('t-asing', 'transfer', 700),
    ]) {
      raw.execute(
        'INSERT INTO transactions (id, tipe, nominal, wallet_id, category_id, '
        "terjadi_pada, dibuat_pada, diubah_pada) VALUES ('$id', '$type', "
        "$amount, 'w1', 'k1', 1, 1, 1)",
      );
    }
    for (final (id, from, to, amount) in [
      ('tr-ok', 'w1', 'w2', 1000),
      ('tr-sama', 'w1', 'w1', 500),
      ('tr-nol', 'w1', 'w2', 0),
    ]) {
      raw.execute(
        'INSERT INTO transfers (id, dari_wallet_id, ke_wallet_id, nominal, '
        "terjadi_pada, dibuat_pada, diubah_pada) VALUES ('$id', '$from', "
        "'$to', $amount, 1, 1, 1)",
      );
    }
    raw.execute('PRAGMA user_version = 3');

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final transaction = await db.select(db.transactions).get();
    expect(transaction.map((t) => t.id).toList(), [
      't-ok',
    ], reason: 'impossible rows must leave the money table');

    final archive = await db
        .customSelect(
          'SELECT id, reason, payload FROM invalid_transactions ORDER BY id',
        )
        .get();
    expect(archive.map((a) => a.read<String>('id')).toList(), [
      't-asing',
      't-minus',
      't-nol',
    ]);
    expect(
      archive
          .firstWhere((a) => a.read<String>('id') == 't-minus')
          .read<String>('payload'),
      contains('amount=-100'),
    );
    expect(
      archive
          .firstWhere((a) => a.read<String>('id') == 't-asing')
          .read<String>('reason'),
      contains('unknown'),
    );

    final transfer = await db.select(db.transfers).get();
    expect(transfer.map((t) => t.id).toList(), ['tr-ok']);
    final archiveTransfer = await db
        .customSelect('SELECT id FROM invalid_transfers ORDER BY id')
        .get();
    expect(archiveTransfer.map((a) => a.read<String>('id')).toList(), [
      'tr-nol',
      'tr-sama',
    ]);

    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'baru',
              type: TransactionType.expense,
              amount: 0,
              walletId: const Value('w1'),
              categoryId: 'k1',
              occurredAt: 1,
              createdAt: 1,
              updatedAt: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );

    final index = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_transactions_occurred_at', "
          "'idx_transfers_occurred_at')",
        )
        .get();
    expect(index, hasLength(2));

    await db
        .into(db.savingGoals)
        .insert(
          SavingGoalsCompanion.insert(
            id: 'g1',
            name: 'Liburan',
            targetAmount: 500000,
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 't-tabungan',
            type: TransactionType.expense,
            amount: 25000,
            goalId: const Value('g1'),
            categoryId: 'k1',
            occurredAt: 1,
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    final fromSavings = await db
        .select(db.transactions)
        .get()
        .then((row) => row.firstWhere((t) => t.id == 't-tabungan'));
    expect(fromSavings.walletId, isNull);
    expect(fromSavings.goalId, 'g1');
  });

  test(
    'v6 legacy schema preserves data and translates stored values',
    () async {
      final raw = sqlite3.openInMemory();
      raw.execute('PRAGMA foreign_keys = OFF');
      createLegacySchema(raw, withGoalId: true);

      raw.execute(
        "INSERT INTO wallets (id, nama, tipe, saldo_awal, ikon, warna, urutan, "
        "diarsipkan, dibuat_pada, diubah_pada) VALUES "
        "('w1', 'Tunai', 'tunai', 1000, 'wallet', 7, 1, 0, 10, 11), "
        "('w2', 'Bank', 'bank', 0, 'account_balance', 8, 2, 1, 12, 13)",
      );
      raw.execute(
        "INSERT INTO categories (id, nama, tipe, ikon, warna, urutan, bawaan, "
        "dibuat_pada, diubah_pada) VALUES "
        "('c1', 'Makan', 'pengeluaran', 'restaurant', 1, 0, 1, 10, 11), "
        "('c2', 'Gaji', 'pemasukan', 'payments', 2, 1, 1, 10, 11), "
        "('c3', 'Update Saldo', 'pengeluaran', 'sync', 3, 2, 1, 10, 11)",
      );
      raw.execute(
        "INSERT INTO saving_goals (id, nama, target_nominal, tenggat, ikon, "
        "warna, tercapai_pada, dibuat_pada, diubah_pada) VALUES "
        "('g1', 'Liburan', 500000, 99, 'savings', 4, NULL, 10, 11)",
      );
      raw.execute(
        "INSERT INTO saving_contributions (id, goal_id, wallet_id, nominal, "
        "catatan, terjadi_pada, dibuat_pada, diubah_pada) VALUES "
        "('sc1', 'g1', 'w1', 20000, 'Nabung', 20, 10, 11)",
      );
      raw.execute(
        "INSERT INTO transactions (id, tipe, nominal, wallet_id, goal_id, "
        "category_id, catatan, terjadi_pada, sumber, dibuat_pada, diubah_pada) "
        "VALUES "
        "('t1', 'pengeluaran', 5000, 'w1', NULL, 'c1', 'Kopi', 30, 'manual', 10, 11), "
        "('t2', 'pengeluaran', 1000, 'w1', NULL, 'c3', NULL, 31, 'manual', 10, 11), "
        "('t3', 'pemasukan', 100000, 'w1', NULL, 'c2', 'Gaji', 32, 'suara', 10, 11), "
        "('t4', 'pengeluaran', 3000, NULL, 'g1', 'c1', NULL, 33, 'manual', 10, 11)",
      );
      raw.execute(
        "INSERT INTO transfers (id, dari_wallet_id, ke_wallet_id, nominal, "
        "catatan, terjadi_pada, dibuat_pada, diubah_pada) VALUES "
        "('tr1', 'w1', 'w2', 7000, 'Pindah', 40, 10, 11)",
      );
      final reminderJson = jsonEncode([
        {'id': 'r1', 'jam': 7, 'menit': 15, 'pesan': 'Sarapan', 'aktif': true},
      ]);
      final aiJson = jsonEncode([
        {
          'id': 'a1',
          'penyedia': 'groq',
          'label': 'Groq',
          'model': 'm',
          'aktif': true,
        },
      ]);
      final failedJson = jsonEncode({'pesan': 'Token salah', 'waktu': 123});
      for (final (key, value) in [
        ('tema', 'gelap'),
        ('saldo_tersembunyi', '1'),
        ('sertakan_target_di_total', '0'),
        ('pengingat_daftar_v1', reminderJson),
        ('sumber_ai_v1', aiJson),
        ('backup_gagal_v1', failedJson),
        ('custom_user_key', 'keep'),
      ]) {
        raw.execute('INSERT INTO app_meta (kunci, nilai) VALUES (?, ?)', [
          key,
          value,
        ]);
      }
      raw.execute('PRAGMA user_version = 6');

      final db = AppDatabase(NativeDatabase.opened(raw));
      addTearDown(db.close);

      final wallet = (await db.select(db.wallets).get()).firstWhere(
        (w) => w.id == 'w1',
      );
      expect(wallet.name, 'Tunai');
      expect(wallet.type, WalletType.cash);
      expect(wallet.initialBalance, 1000);
      expect(wallet.icon, 'wallet');
      expect(wallet.color, 7);
      expect(wallet.sortOrder, 1);
      expect(wallet.archived, isFalse);
      expect(wallet.createdAt, 10);
      expect(wallet.updatedAt, 11);
      final archivedWallet = (await db.select(db.wallets).get()).firstWhere(
        (w) => w.id == 'w2',
      );
      expect(archivedWallet.archived, isTrue);

      final category = (await db.select(db.categories).get()).firstWhere(
        (c) => c.id == 'c1',
      );
      expect(category.name, 'Makan');
      expect(category.type, TransactionType.expense);
      expect(category.defaultValue, isTrue);

      final goal = await db.select(db.savingGoals).getSingleOrNull();
      expect(goal!.name, 'Liburan');
      expect(goal.targetAmount, 500000);
      expect(goal.deadline, 99);

      final contribution = await db.select(db.savingContributions).getSingle();
      expect(contribution.amount, 20000);

      final transactions = await db.select(db.transactions).get();
      expect(transactions, hasLength(4));
      final t1 = transactions.firstWhere((t) => t.id == 't1');
      expect(t1.type, TransactionType.expense);
      expect(t1.amount, 5000);
      expect(t1.note, 'Kopi');
      expect(t1.source, TransactionSource.manual);
      final t2 = transactions.firstWhere((t) => t.id == 't2');
      expect(t2.source, TransactionSource.adjustment);
      final t3 = transactions.firstWhere((t) => t.id == 't3');
      expect(t3.type, TransactionType.income);
      expect(t3.source, TransactionSource.sound);
      final t4 = transactions.firstWhere((t) => t.id == 't4');
      expect(t4.walletId, isNull);
      expect(t4.goalId, 'g1');

      final transfer = await db.select(db.transfers).getSingle();
      expect(transfer.fromWalletId, 'w1');
      expect(transfer.toWalletId, 'w2');
      expect(transfer.amount, 7000);
      expect(transfer.note, 'Pindah');

      final repo = SettingsRepository(db);
      expect(await repo.theme(), 'dark');
      expect(await repo.balanceHidden(), isTrue);
      expect(await repo.includeTargetsInTotal(), isFalse);

      final reminders = await repo.reminderList();
      expect(reminders.single.hour, 7);
      expect(reminders.single.minute, 15);
      expect(reminders.single.message, 'Sarapan');
      expect(reminders.single.active, isTrue);

      final ai = await repo.sourceAi();
      expect(ai, contains('"provider":"groq"'));
      expect(ai, contains('"active":true'));

      final failed = await repo.backupFailed();
      expect(failed!.message, 'Token salah');
      expect(failed.time.millisecondsSinceEpoch, 123);

      expect(await db.readMeta('custom_user_key'), 'keep');
      expect(await db.readMeta('tema'), isNull);

      expect(await db.balanceWallet('w1'), 68000);
      expect(await db.balanceWallet('w2'), 0);

      final legacyTables = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name LIKE 'legacy_%'",
          )
          .get();
      expect(legacyTables, isEmpty);
    },
  );
}
