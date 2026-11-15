import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

/// `CHECK` di tingkat database adalah penjaga terakhir: UI dan repository bisa
/// saja lupa memeriksa, tetapi SQLite tidak. Uji ini membuktikan penjaganya
/// benar-benar terpasang dan benar-benar menolak.
void main() {
  late AppDatabase db;
  late String walletId;
  late String kategoriKeluar;
  late String kategoriMasuk;

  setUp(() async {
    db = AppDatabase.memori();
    walletId = 'w1';
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: walletId,
            nama: 'Tunai',
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
    kategoriKeluar = 'k1';
    kategoriMasuk = 'k2';
    for (final (id, tipe) in [
      (kategoriKeluar, TipeTransaksi.pengeluaran),
      (kategoriMasuk, TipeTransaksi.pemasukan),
    ]) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: id,
              nama: 'Kategori $id',
              tipe: tipe,
              ikon: 'label',
              warna: 1,
              dibuatPada: 1,
              diubahPada: 1,
            ),
          );
    }
  });

  tearDown(() => db.close());

  Future<int> sisip({
    required int nominal,
    required String tipe,
  }) {
    return db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'tx$nominal$tipe',
            tipe: tipe,
            nominal: nominal,
            walletId: Value(walletId),
            categoryId: kategoriKeluar,
            terjadiPada: 1,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
  }

  test('skema memuat CHECK pada transactions dan transfers', () async {
    final baris = await db
        .customSelect(
          "SELECT name, sql FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('transactions', 'transfers')",
        )
        .get();

    expect(baris, hasLength(2));
    for (final b in baris) {
      expect(
        b.read<String>('sql'),
        contains('CHECK'),
        reason: 'tabel ${b.read<String>('name')} harus membawa CHECK',
      );
    }
  });

  test('nominal nol ditolak database', () async {
    await expectLater(
      sisip(nominal: 0, tipe: TipeTransaksi.pengeluaran),
      throwsA(isA<SqliteException>()),
    );
  });

  test('nominal negatif ditolak database', () async {
    await expectLater(
      sisip(nominal: -5000, tipe: TipeTransaksi.pengeluaran),
      throwsA(isA<SqliteException>()),
    );
  });

  test('jenis transaksi asing ditolak database', () async {
    await expectLater(
      sisip(nominal: 5000, tipe: 'transfer'),
      throwsA(isA<SqliteException>()),
    );
  });

  test('nominal positif dengan jenis yang sah diterima', () async {
    await sisip(nominal: 5000, tipe: TipeTransaksi.pengeluaran);
    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('transfer ke dompet yang sama ditolak database', () async {
    await expectLater(
      db
          .into(db.transfers)
          .insert(
            TransfersCompanion.insert(
              id: 't1',
              dariWalletId: walletId,
              keWalletId: walletId,
              nominal: 1000,
              terjadiPada: 1,
              dibuatPada: 1,
              diubahPada: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('transfer bernominal nol ditolak database', () async {
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w2',
            nama: 'Jago',
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
    await expectLater(
      db
          .into(db.transfers)
          .insert(
            TransfersCompanion.insert(
              id: 't2',
              dariWalletId: walletId,
              keWalletId: 'w2',
              nominal: 0,
              terjadiPada: 1,
              dibuatPada: 1,
              diubahPada: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('mengubah nominal menjadi nol juga ditolak', () async {
    await sisip(nominal: 5000, tipe: TipeTransaksi.pengeluaran);
    final id = (await db.select(db.transactions).getSingle()).id;

    await expectLater(
      (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
        const TransactionsCompanion(nominal: Value(0)),
      ),
      throwsA(isA<SqliteException>()),
    );
  });
}
