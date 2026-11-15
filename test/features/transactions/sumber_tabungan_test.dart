import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

/// Pengeluaran boleh dibayar dari dana tabungan. Invarian yang dijaga:
///
/// 1. saldo dompet **tidak** berubah (uangnya sudah keluar saat disetor),
/// 2. dana tabungan berkurang sebesar pengeluarannya,
/// 3. pengeluaran tidak boleh melebihi dana yang tersisa,
/// 4. tepat satu sumber dana per transaksi — dijaga juga oleh `CHECK`.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late TransactionRepository transaksi;
  late GoalRepository target;
  late String walletId;
  late String goalId;
  late String kategori;

  setUp(() async {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    transaksi = TransactionRepository(db);
    target = GoalRepository(db);

    walletId = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 500000,
      ikon: 'wallet',
      warna: 1,
    );
    goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 2000000,
      ikon: 'savings',
      warna: 1,
    );
    kategori = (await (db.select(db.categories)
              ..where((c) => c.tipe.equals(TipeTransaksi.pengeluaran))
              ..limit(1))
            .getSingle())
        .id;
    // Dana tabungan 300.000, diambil dari dompet (saldo jadi 200.000).
    await target.tambahDana(goalId: goalId, walletId: walletId, nominal: 300000);
  });

  tearDown(() => db.close());

  Future<int> saldoDompet() => db.saldoWallet(walletId);

  Future<int> danaTabungan() => transaksi.danaTabungan(goalId);

  Future<int> progresTabungan() async {
    final daftar = await target.watchProgres().first;
    return daftar.firstWhere((p) => p.goalId == goalId).terkumpul;
  }

  Future<String> belanjaDariTabungan(int nominal, {String? id}) {
    return transaksi.simpan(
      id: id,
      tipe: TipeTransaksi.pengeluaran,
      nominal: nominal,
      goalId: goalId,
      categoryId: kategori,
      terjadiPada: DateTime(2026, 3, 10),
    );
  }

  test('pengeluaran dari tabungan tidak memotong saldo dompet', () async {
    final saldoAwal = await saldoDompet();
    expect(saldoAwal, 200000);

    await belanjaDariTabungan(75000);

    expect(await saldoDompet(), saldoAwal, reason: 'dompet tidak boleh ikut');
    expect(await danaTabungan(), 225000);
    expect(await progresTabungan(), 225000);
  });

  test('pengeluaran dari dompet tidak menyentuh dana tabungan', () async {
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 40000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime(2026, 3, 10),
    );

    expect(await saldoDompet(), 160000);
    expect(await danaTabungan(), 300000);
  });

  test('dana tabungan tidak boleh minus', () async {
    await expectLater(
      belanjaDariTabungan(300001),
      throwsA(
        isA<DanaTidakCukupFailure>().having(
          (e) => e.pesan,
          'pesan',
          contains('300.000'),
        ),
      ),
    );
  });

  test('penolakan tidak menulis apa pun', () async {
    await expectLater(
      belanjaDariTabungan(400000),
      throwsA(isA<DanaTidakCukupFailure>()),
    );

    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await danaTabungan(), 300000);
  });

  test('pas menghabiskan dana tabungan tetap boleh', () async {
    await belanjaDariTabungan(300000);
    expect(await danaTabungan(), 0);
    expect(await saldoDompet(), 200000);
  });

  test('nominal boleh dinaikkan selama memakai sisa dana sendiri', () async {
    // 30.000 dari 300.000. Menaikkan baris yang sama ke 250.000 harus boleh:
    // 30.000 itu miliknya sendiri, bukan pemakaian orang lain.
    final id = await belanjaDariTabungan(30000);
    expect(await danaTabungan(), 270000);

    await belanjaDariTabungan(250000, id: id);

    expect(await danaTabungan(), 50000);
    expect((await db.select(db.transactions).get()).length, 1);
  });

  test('menghapus transaksi mengembalikan dana tabungan', () async {
    final id = await belanjaDariTabungan(100000);
    expect(await danaTabungan(), 200000);

    await transaksi.hapus(id);

    expect(await danaTabungan(), 300000);
    expect(await progresTabungan(), 300000);
  });

  test('memindahkan sumber ke dompet mengembalikan dana tabungan', () async {
    final id = await belanjaDariTabungan(100000);
    expect(await danaTabungan(), 200000);

    await belanjaDariTabungan(100000, id: id).catchError((_) => id);
    // Ubah baris yang sama menjadi bersumber dompet.
    await transaksi.simpan(
      id: id,
      tipe: TipeTransaksi.pengeluaran,
      nominal: 100000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime(2026, 3, 10),
    );

    expect(await danaTabungan(), 300000, reason: 'tabungan tidak terpakai lagi');
    expect(await saldoDompet(), 100000);
  });

  test('pemasukan tidak boleh bersumber tabungan', () async {
    await expectLater(
      transaksi.simpan(
        tipe: TipeTransaksi.pemasukan,
        nominal: 10000,
        goalId: goalId,
        categoryId: kategori,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
  });

  test('dua sumber sekaligus ditolak', () async {
    await expectLater(
      transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 10000,
        walletId: walletId,
        goalId: goalId,
        categoryId: kategori,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
  });

  test('tanpa sumber dana ditolak', () async {
    await expectLater(
      transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 10000,
        categoryId: kategori,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
  });

  test('database menolak transaksi tanpa sumber dana', () async {
    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'x1',
              tipe: TipeTransaksi.pengeluaran,
              nominal: 1000,
              categoryId: kategori,
              terjadiPada: 1,
              dibuatPada: 1,
              diubahPada: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('database menolak dua sumber sekaligus', () async {
    await expectLater(
      db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'x2',
              tipe: TipeTransaksi.pengeluaran,
              nominal: 1000,
              walletId: Value(walletId),
              goalId: Value(goalId),
              categoryId: kategori,
              terjadiPada: 1,
              dibuatPada: 1,
              diubahPada: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('baris transaksi membawa sumber tabungan, bukan dompet', () async {
    await belanjaDariTabungan(50000);

    final baris = await transaksi.watchHari(DateTime(2026, 3, 10)).first;
    expect(baris, hasLength(1));
    expect(baris.single.dompet, isNull);
    expect(baris.single.tabungan?.nama, 'Liburan');
  });
}
