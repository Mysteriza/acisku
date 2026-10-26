import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uang harus kembali ke dompet asalnya setiap kali catatan dibatalkan, baik
/// catatan transaksi maupun catatan setoran target tabungan.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late CategoryRepository kategori;
  late TransactionRepository transaksi;
  late GoalRepository target;

  setUp(() {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    kategori = CategoryRepository(db);
    transaksi = TransactionRepository(db);
    target = GoalRepository(db);
  });

  tearDown(() => db.close());

  Future<String> dompetBaru({int saldoAwal = 1000000}) => dompet.simpan(
    nama: 'Tunai',
    tipe: TipeDompet.tunai,
    saldoAwal: saldoAwal,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> kategoriPengeluaran() async {
    final semua = await kategori.watchSemua().first;
    return semua.firstWhere((k) => k.tipe == TipeTransaksi.pengeluaran).id;
  }

  test('hapus transaksi mengembalikan uang ke dompet', () async {
    final walletId = await dompetBaru();
    final categoryId = await kategoriPengeluaran();
    final waktu = DateTime(2026, 10, 26, 9);

    final id = await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 250000,
      walletId: walletId,
      categoryId: categoryId,
      terjadiPada: waktu,
    );
    expect(await db.saldoWallet(walletId), 750000);

    await transaksi.hapus(id);

    expect(
      await db.saldoWallet(walletId),
      1000000,
      reason: 'pengeluaran yang dibatalkan harus utuh kembali',
    );
  });

  test('hapus setoran mengembalikan uang ke dompet asal', () async {
    final walletId = await dompetBaru();
    final goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 5000000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.tambahDana(
      goalId: goalId,
      walletId: walletId,
      nominal: 300000,
    );
    expect(await db.saldoWallet(walletId), 700000);

    final setoran = await db.select(db.savingContributions).get();
    await target.hapusSetoran(setoran.single.id);

    expect(await db.saldoWallet(walletId), 1000000);
    final progres = await target.watchProgres().first;
    expect(progres.single.terkumpul, 0);
  });

  test('tarik dana mengembalikan uang ke dompet', () async {
    final walletId = await dompetBaru();
    final goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 5000000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.tambahDana(
      goalId: goalId,
      walletId: walletId,
      nominal: 400000,
    );
    await target.tarikDana(goalId: goalId, walletId: walletId, nominal: 150000);

    expect(await db.saldoWallet(walletId), 750000);
    final progres = await target.watchProgres().first;
    expect(progres.single.terkumpul, 250000);
  });

  test('setel saldo target tidak mengubah saldo dompet', () async {
    final walletId = await dompetBaru();
    final goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 5000000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.sesuaikanSaldo(goalId: goalId, saldoBaru: 900000);

    final progres = await target.watchProgres().first;
    expect(progres.single.terkumpul, 900000);
    expect(
      await db.saldoWallet(walletId),
      1000000,
      reason: 'penyesuaian tanpa dompet tidak boleh memotong saldo',
    );
  });

  test('target tercapai dilepas lagi setelah dana ditarik', () async {
    final walletId = await dompetBaru();
    final goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 100000,
      ikon: 'flight',
      warna: 0xFF1E6B4E,
    );

    await target.tambahDana(
      goalId: goalId,
      walletId: walletId,
      nominal: 100000,
    );
    var goals = await db.select(db.savingGoals).get();
    expect(goals.single.tercapaiPada, isNotNull);

    await target.tarikDana(goalId: goalId, walletId: walletId, nominal: 50000);

    goals = await db.select(db.savingGoals).get();
    expect(
      goals.single.tercapaiPada,
      isNull,
      reason: 'penanda tercapai tidak boleh tertinggal setelah saldo turun',
    );
  });
}
