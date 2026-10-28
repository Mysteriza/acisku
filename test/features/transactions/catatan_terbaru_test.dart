import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Riwayat catatan dipakai dua hal: isian cepat di bawah kolom catatan, dan
/// sumber belajar kategori. Sumbernya tabel transaksi, jadi tidak ada daftar
/// terpisah yang bisa basi.
void main() {
  late AppDatabase db;
  late TransactionRepository transaksi;
  late String walletId;
  late String kategoriMakan;
  late String kategoriTransport;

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
    final kategori = CategoryRepository(db);
    kategoriMakan = await kategori.simpan(
      nama: 'Makan & Minum',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );
    kategoriTransport = await kategori.simpan(
      nama: 'Transportasi',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<void> catat(String catatan, DateTime waktu, {String? kategori}) =>
      transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 15000,
        walletId: walletId,
        categoryId: kategori ?? kategoriMakan,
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

      final hasil = await transaksi.watchCatatanRiwayat().first;

      expect(
        [for (final c in hasil) c.catatan],
        ['Ayam Sabana', 'Kopi Kenangan'],
      );
    },
  );

  test('kategori yang dipelajari adalah kategori pemakaian terakhir', () async {
    final dasar = DateTime(2026, 10, 20, 9);
    // Catatan yang sama pernah dicatat dengan dua kategori berbeda; yang dipakai
    // untuk belajar harus yang paling baru.
    await catat('Kwetiau', dasar, kategori: kategoriTransport);
    await catat(
      'Kwetiau',
      dasar.add(const Duration(hours: 2)),
      kategori: kategoriMakan,
    );

    final hasil = await transaksi.watchCatatanRiwayat().first;

    expect(hasil.single.catatan, 'Kwetiau');
    expect(hasil.single.kategoriId, kategoriMakan);
  });

  test('saringan kategori mempersempit daftar', () async {
    final dasar = DateTime(2026, 10, 20, 9);
    await catat('Bensin', dasar, kategori: kategoriTransport);
    await catat('Kwetiau', dasar.add(const Duration(hours: 1)));

    final semua = await transaksi.watchCatatanRiwayat().first;
    final hanyaMakan = await transaksi
        .watchCatatanRiwayat(kategoriId: kategoriMakan)
        .first;

    expect([for (final c in semua) c.catatan], ['Kwetiau', 'Bensin']);
    expect([for (final c in hanyaMakan) c.catatan], ['Kwetiau']);
  });

  test('catatan kosong dan transaksi terhapus tidak ditawarkan', () async {
    final dasar = DateTime(2026, 10, 20, 9);
    await catat('Bensin', dasar, kategori: kategoriTransport);
    await catat('   ', dasar.add(const Duration(minutes: 1)));

    final idTerhapus = await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 20000,
      walletId: walletId,
      categoryId: kategoriMakan,
      catatan: 'Sudah dihapus',
      terjadiPada: dasar.add(const Duration(minutes: 2)),
    );
    await transaksi.hapus(idTerhapus);

    final hasil = await transaksi.watchCatatanRiwayat().first;

    expect([for (final c in hasil) c.catatan], ['Bensin']);
  });

  test('daftar dibatasi lima puluh catatan terbaru', () async {
    final dasar = DateTime(2026, 10, 1, 8);
    for (var i = 0; i < 60; i++) {
      await catat('Catatan $i', dasar.add(Duration(minutes: i)));
    }

    final hasil = await transaksi.watchCatatanRiwayat().first;

    expect(hasil, hasLength(50));
    expect(hasil.first.catatan, 'Catatan 59');
  });

  group('kelola catatan', () {
    test('mengubah catatan mengganti teks di semua transaksi', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Kwetiaw', dasar);
      await catat('Kwetiaw', dasar.add(const Duration(hours: 1)));
      await catat('Bensin', dasar.add(const Duration(hours: 2)));

      final jumlah = await transaksi.gantiCatatan(
        lama: 'Kwetiaw',
        baru: 'Kwetiau',
      );

      expect(jumlah, 2);
      final hasil = await transaksi.watchCatatanRiwayat().first;
      expect([for (final c in hasil) c.catatan], ['Bensin', 'Kwetiau']);
    });

    test(
      'mengubah catatan tidak menyentuh nominal, dompet, atau kategori',
      () async {
        final dasar = DateTime(2026, 10, 20, 9);
        final id = await transaksi.simpan(
          tipe: TipeTransaksi.pengeluaran,
          nominal: 17000,
          walletId: walletId,
          categoryId: kategoriMakan,
          catatan: 'Kwetiaw',
          terjadiPada: dasar,
        );

        await transaksi.gantiCatatan(lama: 'Kwetiaw', baru: 'Kwetiau');

        final baris = await transaksi.cariSatu(id);
        expect(baris!.catatan, 'Kwetiau');
        expect(baris.nominal, 17000);
        expect(baris.walletId, walletId);
        expect(baris.categoryId, kategoriMakan);
        expect(baris.terjadiPada, dasar.millisecondsSinceEpoch);
      },
    );

    test('mengosongkan teks saat diubah berarti catatan itu hilang', () async {
      await catat('Sementara', DateTime(2026, 10, 20, 9));

      final jumlah = await transaksi.gantiCatatan(
        lama: 'Sementara',
        baru: '   ',
      );

      expect(jumlah, 1);
      final hasil = await transaksi.watchCatatanRiwayat().first;
      expect(hasil, isEmpty);
    });

    test(
      'menghapus catatan mengosongkan teks tanpa menghapus transaksi',
      () async {
        final dasar = DateTime(2026, 10, 20, 9);
        final id = await transaksi.simpan(
          tipe: TipeTransaksi.pengeluaran,
          nominal: 17000,
          walletId: walletId,
          categoryId: kategoriMakan,
          catatan: 'Kwetiaw',
          terjadiPada: dasar,
        );
        await catat('Kwetiaw', dasar.add(const Duration(hours: 1)));

        expect(await transaksi.jumlahCatatan('Kwetiaw'), 2);
        final jumlah = await transaksi.hapusCatatan('Kwetiaw');

        expect(jumlah, 2);
        expect((await transaksi.cariSatu(id))!.catatan, isNull);
        expect(await transaksi.watchCatatanRiwayat().first, isEmpty);
      },
    );

    test('hitungan pemakaian hanya menghitung transaksi aktif', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Kwetiaw', dasar);
      final id = await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 20000,
        walletId: walletId,
        categoryId: kategoriMakan,
        catatan: 'Kwetiaw',
        terjadiPada: dasar.add(const Duration(hours: 1)),
      );
      await transaksi.hapus(id);

      expect(await transaksi.jumlahCatatan('Kwetiaw'), 1);
    });
  });
}
