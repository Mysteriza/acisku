import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Riwayat catatan dipakai dua hal: isian cepat di bawah kolom catatan, dan
/// sumber belajar kategori. Sumbernya tabel transaksi itu sendiri, dan daftarnya
/// dipisah per jenis sehingga Pengeluaran, Pemasukan, dan Transfer tidak pernah
/// bercampur.
void main() {
  late AppDatabase db;
  late TransactionRepository transaksi;
  late String tunai;
  late String jago;
  late String kategoriMakan;
  late String kategoriTransport;
  late String kategoriGaji;

  setUp(() async {
    db = AppDatabase.memori();
    transaksi = TransactionRepository(db);
    final dompet = WalletRepository(db);
    tunai = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    jago = await dompet.simpan(
      nama: 'Bank Jago',
      tipe: TipeDompet.bank,
      saldoAwal: 0,
      ikon: 'bank',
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
    kategoriGaji = await kategori.simpan(
      nama: 'Gaji',
      tipe: TipeTransaksi.pemasukan,
      ikon: 'payments',
      warna: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<void> catat(
    String catatan,
    DateTime waktu, {
    String? kategori,
    String tipe = TipeTransaksi.pengeluaran,
  }) => transaksi.simpan(
    tipe: tipe,
    nominal: 15000,
    walletId: tunai,
    categoryId:
        kategori ??
        (tipe == TipeTransaksi.pemasukan ? kategoriGaji : kategoriMakan),
    catatan: catatan,
    terjadiPada: waktu,
  );

  Future<void> pindah(String catatan, DateTime waktu) =>
      transaksi.simpanTransfer(
        dariWalletId: tunai,
        keWalletId: jago,
        nominal: 50000,
        catatan: catatan,
        terjadiPada: waktu,
      );

  Future<List<String>> daftarCatatan(String tipe, {String? kategori}) async {
    final hasil = await transaksi
        .watchCatatanRiwayat(tipe: tipe, kategoriId: kategori)
        .first;
    return [for (final c in hasil) c.catatan];
  }

  test(
    'catatan sama tidak diduplikasi dan diurutkan dari yang terbaru',
    () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Ayam Sabana', dasar);
      await catat('Kopi Kenangan', dasar.add(const Duration(hours: 1)));
      await catat('Ayam Sabana', dasar.add(const Duration(hours: 2)));

      expect(await daftarCatatan(TipeTransaksi.pengeluaran), [
        'Ayam Sabana',
        'Kopi Kenangan',
      ]);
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

    final hasil = await transaksi
        .watchCatatanRiwayat(tipe: TipeTransaksi.pengeluaran)
        .first;

    expect(hasil.single.catatan, 'Kwetiau');
    expect(hasil.single.kategoriId, kategoriMakan);
  });

  test('saringan kategori mempersempit daftar', () async {
    final dasar = DateTime(2026, 10, 20, 9);
    await catat('Bensin', dasar, kategori: kategoriTransport);
    await catat('Kwetiau', dasar.add(const Duration(hours: 1)));

    expect(await daftarCatatan(TipeTransaksi.pengeluaran), [
      'Kwetiau',
      'Bensin',
    ]);
    expect(
      await daftarCatatan(TipeTransaksi.pengeluaran, kategori: kategoriMakan),
      ['Kwetiau'],
    );
  });

  test('catatan kosong dan transaksi terhapus tidak ditawarkan', () async {
    final dasar = DateTime(2026, 10, 20, 9);
    await catat('Bensin', dasar, kategori: kategoriTransport);
    await catat('   ', dasar.add(const Duration(minutes: 1)));

    final idTerhapus = await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 20000,
      walletId: tunai,
      categoryId: kategoriMakan,
      catatan: 'Sudah dihapus',
      terjadiPada: dasar.add(const Duration(minutes: 2)),
    );
    await transaksi.hapus(idTerhapus);

    expect(await daftarCatatan(TipeTransaksi.pengeluaran), ['Bensin']);
  });

  test('daftar dibatasi lima puluh catatan terbaru', () async {
    final dasar = DateTime(2026, 10, 1, 8);
    for (var i = 0; i < 60; i++) {
      await catat('Catatan $i', dasar.add(Duration(minutes: i)));
    }

    final hasil = await transaksi
        .watchCatatanRiwayat(tipe: TipeTransaksi.pengeluaran)
        .first;

    expect(hasil, hasLength(50));
    expect(hasil.first.catatan, 'Catatan 59');
  });

  group('pemisahan per jenis', () {
    test('catatan pengeluaran tidak muncul di pemasukan', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Kwetiau', dasar);
      await catat(
        'Gaji Oktober',
        dasar.add(const Duration(hours: 1)),
        tipe: TipeTransaksi.pemasukan,
      );

      expect(await daftarCatatan(TipeTransaksi.pengeluaran), ['Kwetiau']);
      expect(await daftarCatatan(TipeTransaksi.pemasukan), ['Gaji Oktober']);
    });

    test('teks yang sama di dua jenis tetap dua entri terpisah', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Bonus', dasar);
      await catat(
        'Bonus',
        dasar.add(const Duration(hours: 1)),
        tipe: TipeTransaksi.pemasukan,
        kategori: kategoriGaji,
      );

      expect(await daftarCatatan(TipeTransaksi.pengeluaran), ['Bonus']);
      expect(await daftarCatatan(TipeTransaksi.pemasukan), ['Bonus']);
      expect(
        await transaksi.jumlahCatatan('Bonus', tipe: TipeTransaksi.pengeluaran),
        1,
      );
      expect(
        await transaksi.jumlahCatatan('Bonus', tipe: TipeTransaksi.pemasukan),
        1,
      );
    });

    test(
      'catatan transfer diambil dari tabel transfers, tanpa kategori',
      () async {
        final dasar = DateTime(2026, 10, 20, 9);
        await catat('Kwetiau', dasar);
        await pindah('Pindah ke Jago', dasar.add(const Duration(hours: 1)));

        final hasil = await transaksi
            .watchCatatanRiwayat(tipe: TransactionRepository.tipeTransfer)
            .first;

        expect(hasil.single.catatan, 'Pindah ke Jago');
        expect(hasil.single.kategoriId, isNull);
        // Dan tidak bocor ke jenis lain.
        expect(await daftarCatatan(TipeTransaksi.pengeluaran), ['Kwetiau']);
      },
    );

    test('mengubah catatan hanya menyentuh jenisnya sendiri', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Bonus', dasar);
      await catat(
        'Bonus',
        dasar.add(const Duration(hours: 1)),
        tipe: TipeTransaksi.pemasukan,
        kategori: kategoriGaji,
      );

      final jumlah = await transaksi.gantiCatatan(
        lama: 'Bonus',
        baru: 'Bonus Proyek',
        tipe: TipeTransaksi.pemasukan,
      );

      expect(jumlah, 1);
      expect(await daftarCatatan(TipeTransaksi.pemasukan), ['Bonus Proyek']);
      expect(await daftarCatatan(TipeTransaksi.pengeluaran), ['Bonus']);
    });

    test('menghapus catatan hanya menyentuh jenisnya sendiri', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Bonus', dasar);
      await catat(
        'Bonus',
        dasar.add(const Duration(hours: 1)),
        tipe: TipeTransaksi.pemasukan,
        kategori: kategoriGaji,
      );

      await transaksi.hapusCatatan('Bonus', tipe: TipeTransaksi.pengeluaran);

      expect(await daftarCatatan(TipeTransaksi.pengeluaran), isEmpty);
      expect(await daftarCatatan(TipeTransaksi.pemasukan), ['Bonus']);
    });

    test('mengubah catatan transfer hanya menyentuh tabel transfers', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Pindah dana', dasar);
      await pindah('Pindah dana', dasar.add(const Duration(hours: 1)));

      final jumlah = await transaksi.gantiCatatan(
        lama: 'Pindah dana',
        baru: 'Isi Jago',
        tipe: TransactionRepository.tipeTransfer,
      );

      expect(jumlah, 1);
      expect(await daftarCatatan(TransactionRepository.tipeTransfer), [
        'Isi Jago',
      ]);
      expect(await daftarCatatan(TipeTransaksi.pengeluaran), ['Pindah dana']);
    });
  });

  group('kelola catatan', () {
    test('mengubah catatan mengganti teks di semua baris jenis itu', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Kwetiaw', dasar);
      await catat('Kwetiaw', dasar.add(const Duration(hours: 1)));
      await catat('Bensin', dasar.add(const Duration(hours: 2)));

      final jumlah = await transaksi.gantiCatatan(
        lama: 'Kwetiaw',
        baru: 'Kwetiau',
        tipe: TipeTransaksi.pengeluaran,
      );

      expect(jumlah, 2);
      expect(await daftarCatatan(TipeTransaksi.pengeluaran), [
        'Bensin',
        'Kwetiau',
      ]);
    });

    test(
      'mengubah catatan tidak menyentuh nominal, dompet, atau kategori',
      () async {
        final dasar = DateTime(2026, 10, 20, 9);
        final id = await transaksi.simpan(
          tipe: TipeTransaksi.pengeluaran,
          nominal: 17000,
          walletId: tunai,
          categoryId: kategoriMakan,
          catatan: 'Kwetiaw',
          terjadiPada: dasar,
        );

        await transaksi.gantiCatatan(
          lama: 'Kwetiaw',
          baru: 'Kwetiau',
          tipe: TipeTransaksi.pengeluaran,
        );

        final baris = await transaksi.cariSatu(id);
        expect(baris!.catatan, 'Kwetiau');
        expect(baris.nominal, 17000);
        expect(baris.walletId, tunai);
        expect(baris.categoryId, kategoriMakan);
        expect(baris.terjadiPada, dasar.millisecondsSinceEpoch);
      },
    );

    test('mengosongkan teks saat diubah berarti catatan itu hilang', () async {
      await catat('Sementara', DateTime(2026, 10, 20, 9));

      final jumlah = await transaksi.gantiCatatan(
        lama: 'Sementara',
        baru: '   ',
        tipe: TipeTransaksi.pengeluaran,
      );

      expect(jumlah, 1);
      expect(await daftarCatatan(TipeTransaksi.pengeluaran), isEmpty);
    });

    test(
      'menghapus catatan mengosongkan teks tanpa menghapus barisnya',
      () async {
        final dasar = DateTime(2026, 10, 20, 9);
        final id = await transaksi.simpan(
          tipe: TipeTransaksi.pengeluaran,
          nominal: 17000,
          walletId: tunai,
          categoryId: kategoriMakan,
          catatan: 'Kwetiaw',
          terjadiPada: dasar,
        );
        await catat('Kwetiaw', dasar.add(const Duration(hours: 1)));

        expect(
          await transaksi.jumlahCatatan(
            'Kwetiaw',
            tipe: TipeTransaksi.pengeluaran,
          ),
          2,
        );
        final jumlah = await transaksi.hapusCatatan(
          'Kwetiaw',
          tipe: TipeTransaksi.pengeluaran,
        );

        expect(jumlah, 2);
        expect((await transaksi.cariSatu(id))!.catatan, isNull);
        expect(await daftarCatatan(TipeTransaksi.pengeluaran), isEmpty);
      },
    );

    test('hitungan pemakaian hanya menghitung baris aktif', () async {
      final dasar = DateTime(2026, 10, 20, 9);
      await catat('Kwetiaw', dasar);
      final id = await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 20000,
        walletId: tunai,
        categoryId: kategoriMakan,
        catatan: 'Kwetiaw',
        terjadiPada: dasar.add(const Duration(hours: 1)),
      );
      await transaksi.hapus(id);

      expect(
        await transaksi.jumlahCatatan(
          'Kwetiaw',
          tipe: TipeTransaksi.pengeluaran,
        ),
        1,
      );
    });
  });
}
