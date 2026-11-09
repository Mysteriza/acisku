import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

/// Dua jalur yang dulu bisa merusak angka uang tanpa jejak:
/// 1. "Reset seluruh catatan" menjalankan tujuh `delete` terpisah, jadi proses
///    yang mati di antaranya meninggalkan keadaan setengah terhapus.
/// 2. Transfer ke dompet yang sama diterima repository karena UI saja yang
///    menolaknya.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late TransactionRepository transaksi;

  setUp(() async {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    transaksi = TransactionRepository(db);
  });

  tearDown(() => db.close());

  Future<void> isiContoh() async {
    final w1 = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 100000,
      ikon: 'wallet',
      warna: 1,
    );
    final w2 = await dompet.simpan(
      nama: 'Jago',
      tipe: TipeDompet.bank,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );
    final kategori = await (db.select(db.categories)
          ..where((c) => c.tipe.equals(TipeTransaksi.pengeluaran))
          ..limit(1))
        .getSingle();

    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 25000,
      walletId: w1,
      categoryId: kategori.id,
      terjadiPada: DateTime(2026, 3, 10),
    );
    await transaksi.simpanTransfer(
      dariWalletId: w1,
      keWalletId: w2,
      nominal: 10000,
      terjadiPada: DateTime(2026, 3, 11),
    );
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
        .into(db.savingContributions)
        .insert(
          SavingContributionsCompanion.insert(
            id: 'c1',
            goalId: 'g1',
            walletId: Value(w1),
            nominal: 50000,
            terjadiPada: 1,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
  }

  test('reset mengosongkan seluruh tabel data', () async {
    await isiContoh();
    expect(await db.select(db.transactions).get(), isNotEmpty);

    await db.hapusSeluruhData();

    for (final jumlah in [
      (await db.select(db.savingContributions).get()).length,
      (await db.select(db.transactions).get()).length,
      (await db.select(db.transfers).get()).length,
      (await db.select(db.savingGoals).get()).length,
      (await db.select(db.categories).get()).length,
      (await db.select(db.wallets).get()).length,
      (await db.select(db.appMeta).get()).length,
    ]) {
      expect(jumlah, 0);
    }
  });

  test('reset yang gagal di tengah tidak menghapus apa pun', () async {
    await isiContoh();
    final transaksiAwal = (await db.select(db.transactions).get()).length;
    final dompetAwal = (await db.select(db.wallets).get()).length;

    // Penghapusan kategori dipaksa gagal, tepat setelah tabel-tabel lain
    // seharusnya sudah terhapus. Tanpa satu transaksi, transaksi dan setoran
    // akan hilang sementara dompet masih ada.
    await db.customStatement(
      'CREATE TRIGGER gagal_hapus BEFORE DELETE ON categories '
      "BEGIN SELECT RAISE(ABORT, 'uji'); END",
    );

    await expectLater(
      db.hapusSeluruhData(),
      throwsA(isA<SqliteException>()),
    );

    expect(await db.select(db.transactions).get(), hasLength(transaksiAwal));
    expect(await db.select(db.wallets).get(), hasLength(dompetAwal));
    expect(await db.select(db.savingContributions).get(), hasLength(1));
  });

  test('transfer ke dompet yang sama ditolak repository', () async {
    final id = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );

    await expectLater(
      transaksi.simpanTransfer(
        dariWalletId: id,
        keWalletId: id,
        nominal: 1000,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.transfers).get(), isEmpty);
  });

  test('transfer bernominal nol ditolak repository', () async {
    final a = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );
    final b = await dompet.simpan(
      nama: 'Jago',
      tipe: TipeDompet.bank,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );

    await expectLater(
      transaksi.simpanTransfer(
        dariWalletId: a,
        keWalletId: b,
        nominal: 0,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.transfers).get(), isEmpty);
  });
}
