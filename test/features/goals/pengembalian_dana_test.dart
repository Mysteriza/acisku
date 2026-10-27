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

  group('hapus target mengembalikan dana', () {
    Future<String> targetBaru() => target.simpan(
      nama: 'Motor Baru',
      targetNominal: 5000000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    test('dana kembali ke setiap dompet asal, tepat jumlahnya', () async {
      final tunai = await dompetBaru();
      final rekening = await dompet.simpan(
        nama: 'Bank Jago',
        tipe: TipeDompet.bank,
        saldoAwal: 500000,
        ikon: 'wallet',
        warna: 0xFF1E6B4E,
      );
      final goalId = await targetBaru();

      await target.tambahDana(goalId: goalId, walletId: tunai, nominal: 250000);
      await target.tambahDana(
        goalId: goalId,
        walletId: rekening,
        nominal: 120000,
      );

      expect(await db.saldoWallet(tunai), 750000);
      expect(await db.saldoWallet(rekening), 380000);

      await target.hapus(goalId);

      expect(
        await db.saldoWallet(tunai),
        1000000,
        reason: 'dana dari dompet Tunai harus utuh kembali',
      );
      expect(
        await db.saldoWallet(rekening),
        500000,
        reason: 'dana dari dompet Bank Jago harus utuh kembali',
      );
    });

    test('setoran tanpa asal dompet tidak menggeser dompet mana pun', () async {
      final tunai = await dompetBaru();
      final goalId = await targetBaru();

      await target.tambahDana(goalId: goalId, nominal: 200000);
      await target.tambahDana(goalId: goalId, walletId: tunai, nominal: 100000);
      expect(await db.saldoWallet(tunai), 900000);

      await target.hapus(goalId);

      expect(
        await db.saldoWallet(tunai),
        1000000,
        reason: 'dana tanpa asal dompet tidak boleh menambah saldo dompet',
      );
    });

    test('target dan setorannya hilang dari daftar sesudah dihapus', () async {
      final tunai = await dompetBaru();
      final goalId = await targetBaru();
      await target.tambahDana(goalId: goalId, walletId: tunai, nominal: 100000);

      await target.hapus(goalId);

      expect(await target.watchAktif().first, isEmpty);
      expect(await target.watchRiwayat(goalId).first, isEmpty);
    });

    test(
      'danaKembaliPerDompet memperkirakan pengembalian per dompet',
      () async {
        final tunai = await dompetBaru();
        final rekening = await dompet.simpan(
          nama: 'Bank Jago',
          tipe: TipeDompet.bank,
          saldoAwal: 0,
          ikon: 'wallet',
          warna: 0xFF1E6B4E,
        );
        final goalId = await targetBaru();

        await target.tambahDana(
          goalId: goalId,
          walletId: tunai,
          nominal: 70000,
        );
        await target.tambahDana(
          goalId: goalId,
          walletId: rekening,
          nominal: 30000,
        );
        await target.tambahDana(goalId: goalId, nominal: 50000);

        final kembali = await target.danaKembaliPerDompet(goalId);

        expect(kembali, {tunai: 70000, rekening: 30000});
        expect(
          kembali.values.fold<int>(0, (a, b) => a + b),
          100000,
          reason: 'dana tanpa asal dompet tidak ikut dihitung kembali',
        );
      },
    );
  });
}
