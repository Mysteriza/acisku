import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kategori bawaan sekarang boleh dihapus, dan yang terhapus hilang dari daftar
/// aktif tanpa menghapus riwayat transaksinya.
void main() {
  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    db = AppDatabase.memori();
    repo = CategoryRepository(db);
  });

  tearDown(() => db.close());

  test('kategori bawaan bisa dihapus', () async {
    final sebelum = await repo.watchSemua().first;
    final bawaan = sebelum.firstWhere((k) => k.bawaan);

    await repo.hapus(bawaan.id);

    final sesudah = await repo.watchSemua().first;
    expect(sesudah.any((k) => k.id == bawaan.id), isFalse);
    expect(sesudah, isNotEmpty, reason: 'kategori lain tidak ikut terhapus');
  });

  test('kategori buatan pengguna bisa dihapus', () async {
    final id = await repo.simpan(
      nama: 'Kopi',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'coffee',
      warna: 0xFF1E6B4E,
    );

    await repo.hapus(id);

    final sesudah = await repo.watchSemua().first;
    expect(sesudah.any((k) => k.id == id), isFalse);
  });

  test('nama kategori yang dihapus boleh dipakai lagi', () async {
    final id = await repo.simpan(
      nama: 'Kopi',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'coffee',
      warna: 0xFF1E6B4E,
    );
    await repo.hapus(id);

    expect(await repo.namaTerpakai('Kopi', TipeTransaksi.pengeluaran), isFalse);
  });

  test(
    'riwayat transaksi tetap menampilkan nama kategori yang dihapus',
    () async {
      final walletId = await WalletRepository(db).simpan(
        nama: 'Tunai',
        tipe: TipeDompet.tunai,
        saldoAwal: 0,
        ikon: 'wallet',
        warna: 0xFF1E6B4E,
      );
      final kategori = await repo.simpan(
        nama: 'Kopi',
        tipe: TipeTransaksi.pengeluaran,
        ikon: 'coffee',
        warna: 0xFF1E6B4E,
      );
      final transaksi = TransactionRepository(db);
      final waktu = DateTime(2026, 10, 26, 9);
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 18000,
        walletId: walletId,
        categoryId: kategori,
        terjadiPada: waktu,
      );

      await repo.hapus(kategori);

      final baris = await transaksi.watchHari(waktu).first;
      expect(baris.single.kategori.nama, 'Kopi');
    },
  );
}
