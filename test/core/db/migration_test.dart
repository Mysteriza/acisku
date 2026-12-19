import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/seed.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Migration from scheme version 1 (wallet_id mandatory) to version 2 (wallet_id allowed
/// empty) must retain all existing deposits, and migrate to
/// version 3 should add the "Balance Update" category without touching the category
/// user.
void main() {
  test('migrasi v1 ke v2 mempertahankan setoran lama', () async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = OFF');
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
        wallet_id TEXT NOT NULL REFERENCES wallets(id),
        nominal INTEGER NOT NULL,
        catatan TEXT NULL,
        terjadi_pada INTEGER NOT NULL,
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
    // User-defined categories: migration should not change them.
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
      "INSERT INTO saving_contributions (id, goal_id, wallet_id, nominal, "
      "terjadi_pada, dibuat_pada, diubah_pada) "
      "VALUES ('c1', 'g1', 'w1', 100000, 1, 1, 1)",
    );
    raw.execute(
      'CREATE INDEX idx_kontribusi_goal ON saving_contributions (goal_id)',
    );
    raw.execute('PRAGMA user_version = 1');

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    // The first query triggers onUpgrade.
    final lama = await db.select(db.savingContributions).get();
    expect(lama, hasLength(1));
    expect(lama.single.walletId, 'w1');
    expect(lama.single.nominal, 100000);

    // The column can now be empty.
    await db
        .into(db.savingContributions)
        .insert(
          SavingContributionsCompanion.insert(
            id: 'c2',
            goalId: 'g1',
            walletId: const Value(null),
            nominal: 25000,
            terjadiPada: 2,
            dibuatPada: 2,
            diubahPada: 2,
          ),
        );

    final baru = await db.select(db.savingContributions).get();
    expect(baru, hasLength(2));
    expect(baru.firstWhere((b) => b.id == 'c2').walletId, isNull);

    // Tables are recreated during migration; The index must also be re-created.
    final index = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name = 'idx_kontribusi_goal'",
        )
        .get();
    expect(index, hasLength(1));

    // Migration v3: "Balance Update" category is available for both directions, and
    // user categories are untouched.
    final category = await db.select(db.categories).get();
    final updateBalance = category.where(
      (k) => k.nama == categoryUpdateBalance,
    );
    expect(updateBalance, hasLength(2));
    expect(updateBalance.map((k) => k.tipe).toSet(), {
      TransactionType.expense,
      TransactionType.income,
    });
    expect(category.where((k) => k.nama == 'Kopi'), hasLength(1));
  });

  /// Installation stopping at version 2 is the most common situation
  /// encountered on a real device: the default category is already filled, so migrate
  /// must add "Update Balance" without duplicating the existing one.
  test('migrasi v2 ke v3 menambah Update Saldo sekali saja', () async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = OFF');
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
      CREATE TABLE transactions (
        id TEXT NOT NULL PRIMARY KEY,
        tipe TEXT NOT NULL,
        nominal INTEGER NOT NULL,
        wallet_id TEXT NOT NULL REFERENCES wallets(id),
        category_id TEXT NOT NULL REFERENCES categories(id),
        catatan TEXT NULL,
        terjadi_pada INTEGER NOT NULL,
        sumber TEXT NOT NULL DEFAULT 'manual',
        dibuat_pada INTEGER NOT NULL,
        diubah_pada INTEGER NOT NULL,
        dihapus_pada INTEGER NULL
      )
    ''');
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
    raw.execute('''
      CREATE TABLE app_meta (
        kunci TEXT NOT NULL PRIMARY KEY,
        nilai TEXT NOT NULL
      )
    ''');
    // Typical state of a version 2 device: built-in category + one user category.
    for (final (id, nama, tipe) in [
      ('p1', 'Makan & Minum', TransactionType.expense),
      ('p2', 'Lainnya', TransactionType.expense),
      ('m1', 'Gaji', TransactionType.income),
      ('m2', 'Lainnya', TransactionType.income),
      ('k1', 'Kopi', TransactionType.expense),
    ]) {
      raw.execute(
        'INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, '
        "diubah_pada) VALUES ('$id', '$nama', '$tipe', 'label', 1, 1, 1)",
      );
    }
    raw.execute("PRAGMA user_version = 2");

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final category = await db.select(db.categories).get();

    final updateBalance = category.where(
      (k) => k.nama == categoryUpdateBalance,
    );
    expect(
      updateBalance,
      hasLength(2),
      reason: 'satu per jenis, tidak lebih walau "Lainnya" sudah ada',
    );
    expect(updateBalance.map((k) => k.tipe).toSet(), {
      TransactionType.expense,
      TransactionType.income,
    });

    // The old categories remain intact, including two different "Other" types.
    expect(category.where((k) => k.nama == 'Kopi'), hasLength(1));
    expect(category.where((k) => k.nama == 'Lainnya'), hasLength(2));
    expect(category, hasLength(7));
  });

  /// Version 4 adds `CHECK` to `transactions` and `transfers`. Building
  /// resetting the table means copying each row to a new table, so one row
  /// breaking legacy will derail the entire migration — the app can't
  /// opened completely. This test ensures such lines are neutralized more
  /// first, **without** deleting it and without making up a new nominal.
  test('migrasi v3 ke v4 menetralkan baris yang melanggar CHECK', () async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = OFF');
    for (final ddl in [
      '''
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
      ''',
      '''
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
      ''',
      '''
      CREATE TABLE transactions (
        id TEXT NOT NULL PRIMARY KEY,
        tipe TEXT NOT NULL,
        nominal INTEGER NOT NULL,
        wallet_id TEXT NOT NULL REFERENCES wallets(id),
        category_id TEXT NOT NULL REFERENCES categories(id),
        catatan TEXT NULL,
        terjadi_pada INTEGER NOT NULL,
        sumber TEXT NOT NULL DEFAULT 'manual',
        dibuat_pada INTEGER NOT NULL,
        diubah_pada INTEGER NOT NULL,
        dihapus_pada INTEGER NULL
      )
      ''',
      '''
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
      ''',
      '''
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
      ''',
      '''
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
      ''',
      '''
      CREATE TABLE app_meta (
        kunci TEXT NOT NULL PRIMARY KEY,
        nilai TEXT NOT NULL
      )
      ''',
    ]) {
      raw.execute(ddl);
    }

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
    for (final (id, tipe, nominal) in [
      ('t-ok', 'pengeluaran', 5000),
      ('t-nol', 'pengeluaran', 0),
      ('t-minus', 'pengeluaran', -100),
      ('t-asing', 'transfer', 700),
    ]) {
      raw.execute(
        'INSERT INTO transactions (id, tipe, nominal, wallet_id, category_id, '
        "terjadi_pada, dibuat_pada, diubah_pada) VALUES ('$id', '$tipe', "
        "$nominal, 'w1', 'k1', 1, 1, 1)",
      );
    }
    for (final (id, from, to, nominal) in [
      ('tr-ok', 'w1', 'w2', 1000),
      ('tr-sama', 'w1', 'w1', 500),
      ('tr-nol', 'w1', 'w2', 0),
    ]) {
      raw.execute(
        'INSERT INTO transfers (id, dari_wallet_id, ke_wallet_id, nominal, '
        "terjadi_pada, dibuat_pada, diubah_pada) VALUES ('$id', '$from', "
        "'$to', $nominal, 1, 1, 1)",
      );
    }
    raw.execute('PRAGMA user_version = 3');

    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final transaction = await db.select(db.transactions).get();
    expect(transaction.map((t) => t.id).toList(), [
      't-ok',
    ], reason: 'baris mustahil keluar dari tabel yang dihitung');

    // The row is not lost: it is stored in the archive table along with the reason.
    final archive = await db
        .customSelect(
          'SELECT id, alasan, muatan FROM transactions_tidak_sah ORDER BY id',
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
          .read<String>('muatan'),
      contains('nominal=-100'),
      reason: 'nominal asli disimpan apa adanya, bukan dikarang ulang',
    );
    expect(
      archive
          .firstWhere((a) => a.read<String>('id') == 't-asing')
          .read<String>('alasan'),
      contains('jenis'),
    );

    final transfer = await db.select(db.transfers).get();
    expect(transfer.map((t) => t.id).toList(), ['tr-ok']);
    final archiveTransfer = await db
        .customSelect('SELECT id FROM transfers_tidak_sah ORDER BY id')
        .get();
    expect(archiveTransfer.map((a) => a.read<String>('id')).toList(), [
      'tr-nol',
      'tr-sama',
    ]);

    // The new guard comes into effect after the migration.
    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'baru',
              tipe: TransactionType.expense,
              nominal: 0,
              walletId: Value('w1'),
              categoryId: 'k1',
              terjadiPada: 1,
              dibuatPada: 1,
              diubahPada: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );

    // The table is recreated; The index must be there again.
    final index = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_tx_tanggal', 'idx_transfer_tanggal')",
        )
        .get();
    expect(index, hasLength(2));

    // Version 5: the source of funds can be savings. The new `goal_id` column comes after
    // migration, and `wallet_id` can now be empty.
    await db
        .into(db.savingGoals)
        .insert(
          SavingGoalsCompanion.insert(
            id: 'g1',
            nama: 'Liburan',
            targetNominal: 500000,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 't-tabungan',
            tipe: TransactionType.expense,
            nominal: 25000,
            goalId: const Value('g1'),
            categoryId: 'k1',
            terjadiPada: 1,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
    final fromSavings = await db
        .select(db.transactions)
        .get()
        .then((row) => row.firstWhere((t) => t.id == 't-tabungan'));
    expect(fromSavings.walletId, isNull);
    expect(fromSavings.goalId, 'g1');
  });
}
