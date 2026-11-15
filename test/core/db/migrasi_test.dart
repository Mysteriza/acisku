import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/seed.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Migrasi dari skema versi 1 (wallet_id wajib) ke versi 2 (wallet_id boleh
/// kosong) harus mempertahankan seluruh setoran yang sudah ada, dan migrasi ke
/// versi 3 harus menambahkan kategori "Update Saldo" tanpa menyentuh kategori
/// pengguna.
void main() {
  test('migrasi v1 ke v2 mempertahankan setoran lama', () async {
    final mentah = sqlite3.openInMemory();
    mentah.execute('PRAGMA foreign_keys = OFF');
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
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
    // Kategori buatan pengguna: migrasi tidak boleh mengubahnya.
    mentah.execute(
      "INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, "
      "diubah_pada) VALUES ('k1', 'Kopi', 'pengeluaran', 'coffee', 1, 1, 1)",
    );
    mentah.execute(
      "INSERT INTO wallets (id, nama, dibuat_pada, diubah_pada) "
      "VALUES ('w1', 'Tunai', 1, 1)",
    );
    mentah.execute(
      "INSERT INTO saving_goals (id, nama, target_nominal, dibuat_pada, "
      "diubah_pada) VALUES ('g1', 'Liburan', 500000, 1, 1)",
    );
    mentah.execute(
      "INSERT INTO saving_contributions (id, goal_id, wallet_id, nominal, "
      "terjadi_pada, dibuat_pada, diubah_pada) "
      "VALUES ('c1', 'g1', 'w1', 100000, 1, 1, 1)",
    );
    mentah.execute(
      'CREATE INDEX idx_kontribusi_goal ON saving_contributions (goal_id)',
    );
    mentah.execute('PRAGMA user_version = 1');

    final db = AppDatabase(NativeDatabase.opened(mentah));
    addTearDown(db.close);

    // Query pertama memicu onUpgrade.
    final lama = await db.select(db.savingContributions).get();
    expect(lama, hasLength(1));
    expect(lama.single.walletId, 'w1');
    expect(lama.single.nominal, 100000);

    // Kolomnya kini boleh kosong.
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

    // Tabel dibuat ulang saat migrasi; indeksnya harus ikut dibuat ulang.
    final indeks = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name = 'idx_kontribusi_goal'",
        )
        .get();
    expect(indeks, hasLength(1));

    // Migrasi v3: kategori "Update Saldo" tersedia untuk kedua arah, dan
    // kategori pengguna tidak tersentuh.
    final kategori = await db.select(db.categories).get();
    final updateSaldo = kategori.where((k) => k.nama == kategoriUpdateSaldo);
    expect(updateSaldo, hasLength(2));
    expect(updateSaldo.map((k) => k.tipe).toSet(), {
      TipeTransaksi.pengeluaran,
      TipeTransaksi.pemasukan,
    });
    expect(kategori.where((k) => k.nama == 'Kopi'), hasLength(1));
  });

  /// Instalasi yang berhenti di versi 2 adalah keadaan yang paling banyak
  /// dijumpai di perangkat nyata: kategori bawaan sudah terisi, jadi migrasi
  /// harus menambah "Update Saldo" tanpa menggandakan yang sudah ada.
  test('migrasi v2 ke v3 menambah Update Saldo sekali saja', () async {
    final mentah = sqlite3.openInMemory();
    mentah.execute('PRAGMA foreign_keys = OFF');
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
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
    mentah.execute('''
      CREATE TABLE app_meta (
        kunci TEXT NOT NULL PRIMARY KEY,
        nilai TEXT NOT NULL
      )
    ''');
    // Keadaan khas perangkat versi 2: kategori bawaan + satu kategori pengguna.
    for (final (id, nama, tipe) in [
      ('p1', 'Makan & Minum', TipeTransaksi.pengeluaran),
      ('p2', 'Lainnya', TipeTransaksi.pengeluaran),
      ('m1', 'Gaji', TipeTransaksi.pemasukan),
      ('m2', 'Lainnya', TipeTransaksi.pemasukan),
      ('k1', 'Kopi', TipeTransaksi.pengeluaran),
    ]) {
      mentah.execute(
        'INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, '
        "diubah_pada) VALUES ('$id', '$nama', '$tipe', 'label', 1, 1, 1)",
      );
    }
    mentah.execute("PRAGMA user_version = 2");

    final db = AppDatabase(NativeDatabase.opened(mentah));
    addTearDown(db.close);

    final kategori = await db.select(db.categories).get();

    final updateSaldo = kategori.where((k) => k.nama == kategoriUpdateSaldo);
    expect(
      updateSaldo,
      hasLength(2),
      reason: 'satu per jenis, tidak lebih walau "Lainnya" sudah ada',
    );
    expect(updateSaldo.map((k) => k.tipe).toSet(), {
      TipeTransaksi.pengeluaran,
      TipeTransaksi.pemasukan,
    });

    // Kategori lama tetap utuh, termasuk dua "Lainnya" yang berbeda jenis.
    expect(kategori.where((k) => k.nama == 'Kopi'), hasLength(1));
    expect(kategori.where((k) => k.nama == 'Lainnya'), hasLength(2));
    expect(kategori, hasLength(7));
  });

  /// Versi 4 menambahkan `CHECK` pada `transactions` dan `transfers`. Membangun
  /// ulang tabel berarti menyalin setiap baris ke tabel baru, jadi satu baris
  /// lama yang melanggar akan menggagalkan seluruh migrasi — aplikasi tidak bisa
  /// dibuka sama sekali. Uji ini memastikan baris seperti itu dinetralkan lebih
  /// dulu, **tanpa** menghapusnya dan tanpa mengarang nominal baru.
  test('migrasi v3 ke v4 menetralkan baris yang melanggar CHECK', () async {
    final mentah = sqlite3.openInMemory();
    mentah.execute('PRAGMA foreign_keys = OFF');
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
      mentah.execute(ddl);
    }

    for (final id in ['w1', 'w2']) {
      mentah.execute(
        'INSERT INTO wallets (id, nama, dibuat_pada, diubah_pada) '
        "VALUES ('$id', 'Dompet $id', 1, 1)",
      );
    }
    mentah.execute(
      "INSERT INTO categories (id, nama, tipe, ikon, warna, dibuat_pada, "
      "diubah_pada) VALUES ('k1', 'Makan', 'pengeluaran', 'label', 1, 1, 1)",
    );
    for (final (id, tipe, nominal) in [
      ('t-ok', 'pengeluaran', 5000),
      ('t-nol', 'pengeluaran', 0),
      ('t-minus', 'pengeluaran', -100),
      ('t-asing', 'transfer', 700),
    ]) {
      mentah.execute(
        'INSERT INTO transactions (id, tipe, nominal, wallet_id, category_id, '
        "terjadi_pada, dibuat_pada, diubah_pada) VALUES ('$id', '$tipe', "
        "$nominal, 'w1', 'k1', 1, 1, 1)",
      );
    }
    for (final (id, dari, ke, nominal) in [
      ('tr-ok', 'w1', 'w2', 1000),
      ('tr-sama', 'w1', 'w1', 500),
      ('tr-nol', 'w1', 'w2', 0),
    ]) {
      mentah.execute(
        'INSERT INTO transfers (id, dari_wallet_id, ke_wallet_id, nominal, '
        "terjadi_pada, dibuat_pada, diubah_pada) VALUES ('$id', '$dari', "
        "'$ke', $nominal, 1, 1, 1)",
      );
    }
    mentah.execute('PRAGMA user_version = 3');

    final db = AppDatabase(NativeDatabase.opened(mentah));
    addTearDown(db.close);

    final transaksi = await db.select(db.transactions).get();
    expect(
      transaksi.map((t) => t.id).toList(),
      ['t-ok'],
      reason: 'baris mustahil keluar dari tabel yang dihitung',
    );

    // Barisnya tidak hilang: tersimpan di tabel arsip beserta alasannya.
    final arsip = await db
        .customSelect(
          'SELECT id, alasan, muatan FROM transactions_tidak_sah ORDER BY id',
        )
        .get();
    expect(arsip.map((a) => a.read<String>('id')).toList(), [
      't-asing',
      't-minus',
      't-nol',
    ]);
    expect(
      arsip
          .firstWhere((a) => a.read<String>('id') == 't-minus')
          .read<String>('muatan'),
      contains('nominal=-100'),
      reason: 'nominal asli disimpan apa adanya, bukan dikarang ulang',
    );
    expect(
      arsip
          .firstWhere((a) => a.read<String>('id') == 't-asing')
          .read<String>('alasan'),
      contains('jenis'),
    );

    final transfer = await db.select(db.transfers).get();
    expect(transfer.map((t) => t.id).toList(), ['tr-ok']);
    final arsipTransfer = await db
        .customSelect('SELECT id FROM transfers_tidak_sah ORDER BY id')
        .get();
    expect(arsipTransfer.map((a) => a.read<String>('id')).toList(), [
      'tr-nol',
      'tr-sama',
    ]);

    // Penjaga baru mulai berlaku sesudah migrasi.
    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'baru',
              tipe: TipeTransaksi.pengeluaran,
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

    // Tabel dibuat ulang; indeksnya harus ikut ada lagi.
    final indeks = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name IN ('idx_tx_tanggal', 'idx_transfer_tanggal')",
        )
        .get();
    expect(indeks, hasLength(2));

    // Versi 5: sumber dana boleh tabungan. Kolom `goal_id` baru ada setelah
    // migrasi, dan `wallet_id` kini boleh kosong.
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
            tipe: TipeTransaksi.pengeluaran,
            nominal: 25000,
            goalId: const Value('g1'),
            categoryId: 'k1',
            terjadiPada: 1,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
    final dariTabungan = await db
        .select(db.transactions)
        .get()
        .then(
          (baris) => baris.firstWhere((t) => t.id == 't-tabungan'),
        );
    expect(dariTabungan.walletId, isNull);
    expect(dariTabungan.goalId, 'g1');
  });
}
