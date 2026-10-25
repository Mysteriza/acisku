import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Alur data inti: dompet → transaksi → saldo → ringkasan → pencarian.
/// Semua diuji pada database SQLite asli (mode memori), bukan tiruan.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late TransactionRepository transaksi;

  setUp(() {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    transaksi = TransactionRepository(db);
  });

  tearDown(() => db.close());

  Future<String> kategoriPertama(String tipe) async {
    final baris = await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(tipe))).get();
    return baris.first.id;
  }

  test('transaksi mengubah saldo dompet dan ringkasan hari', () async {
    final walletId = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 500000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final kategoriKeluar = await kategoriPertama(TipeTransaksi.pengeluaran);
    final kategoriMasuk = await kategoriPertama(TipeTransaksi.pemasukan);
    final sekarang = DateTime.now();

    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 125000,
      walletId: walletId,
      categoryId: kategoriKeluar,
      catatan: 'makan siang',
      terjadiPada: sekarang,
    );
    await transaksi.simpan(
      tipe: TipeTransaksi.pemasukan,
      nominal: 50000,
      walletId: walletId,
      categoryId: kategoriMasuk,
      terjadiPada: sekarang,
    );

    final saldo = await db.watchSaldoSemua().first;
    expect(saldo.single.saldo, 425000);

    final ringkasan = await db.watchRingkasanHari(sekarang).first;
    expect(ringkasan.masuk, 50000);
    expect(ringkasan.keluar, 125000);
  });

  test('saldo awal saja sudah tercatat sebagai saldo dompet', () async {
    await dompet.simpan(
      nama: 'Tabungan',
      tipe: TipeDompet.bank,
      saldoAwal: 750000,
      ikon: 'savings',
      warna: 0xFF2A8462,
    );

    final saldo = await db.watchSaldoSemua().first;
    expect(saldo.single.saldo, 750000);
    expect(saldo.single.nama, 'Tabungan');
  });

  test('pencarian menemukan transaksi lewat catatan', () async {
    final walletId = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 100000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);

    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 20000,
      walletId: walletId,
      categoryId: kategori,
      catatan: 'kopi pagi',
      terjadiPada: DateTime.now(),
    );
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 30000,
      walletId: walletId,
      categoryId: kategori,
      catatan: 'bensin',
      terjadiPada: DateTime.now(),
    );

    final hasil = await transaksi.cari(kata: 'kopi').first;
    expect(hasil.length, 1);
    expect(hasil.single.transaksi.catatan, 'kopi pagi');
  });

  test('filter rentang nominal menyaring hasil pencarian', () async {
    final walletId = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);

    for (final nominal in [15000, 150000, 1500000]) {
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: nominal,
        walletId: walletId,
        categoryId: kategori,
        terjadiPada: DateTime.now(),
      );
    }

    final hasil = await transaksi
        .cari(minNominal: 100000, maxNominal: 200000)
        .first;
    expect(hasil.length, 1);
    expect(hasil.single.transaksi.nominal, 150000);
  });
}
