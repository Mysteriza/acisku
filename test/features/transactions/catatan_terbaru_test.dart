import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Isian cepat catatan diambil dari transaksi terakhir: tanpa duplikat,
/// terbaru dulu, dan dibatasi lima belas entri.
void main() {
  late AppDatabase db;
  late TransactionRepository transaksi;
  late String walletId;
  late String categoryId;

  setUp(() async {
    db = AppDatabase.memori();
    transaksi = TransactionRepository(db);
    walletId = await WalletRepository(db).simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    categoryId = (await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(TipeTransaksi.pengeluaran))).get()).first.id;
  });

  tearDown(() => db.close());

  Future<void> catat(String catatan, DateTime waktu) => transaksi.simpan(
    tipe: TipeTransaksi.pengeluaran,
    nominal: 15000,
    walletId: walletId,
    categoryId: categoryId,
    catatan: catatan,
    terjadiPada: waktu,
  );

  test(
    'catatan sama tidak diduplikasi dan diurutkan dari yang terbaru',
    () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Ayam Sabana', dasar);
      await catat('Kopi Kenangan', dasar.add(const Duration(hours: 1)));
      await catat('Ayam Sabana', dasar.add(const Duration(hours: 2)));

      final hasil = await transaksi.watchCatatanTerbaru().first;

      expect(hasil, ['Ayam Sabana', 'Kopi Kenangan']);
    },
  );

  test('catatan kosong dan transaksi terhapus tidak ditawarkan', () async {
    final dasar = DateTime(2026, 10, 20, 9);
    await catat('Bensin', dasar);
    await catat('   ', dasar.add(const Duration(minutes: 1)));

    final idTerhapus = await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 20000,
      walletId: walletId,
      categoryId: categoryId,
      catatan: 'Sudah dihapus',
      terjadiPada: dasar.add(const Duration(minutes: 2)),
    );
    await transaksi.hapus(idTerhapus);

    final hasil = await transaksi.watchCatatanTerbaru().first;

    expect(hasil, ['Bensin']);
  });

  test('daftar dibatasi lima belas entri', () async {
    final dasar = DateTime(2026, 10, 1, 8);
    for (var i = 0; i < 20; i++) {
      await catat('Catatan $i', dasar.add(Duration(minutes: i)));
    }

    final hasil = await transaksi.watchCatatanTerbaru().first;

    expect(hasil, hasLength(15));
    // Yang terbaru tetap di depan.
    expect(hasil.first, 'Catatan 19');
  });
}
