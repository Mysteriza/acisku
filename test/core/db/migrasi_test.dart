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
}
