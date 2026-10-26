import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/services/voice/penafsir_transaksi.dart';
import 'package:flutter_test/flutter_test.dart';

/// Input suara mengisi empat kolom sekaligus tanpa menunggu urutan isian
/// manual (jumlah → dompet → kategori).
void main() {
  Dompet dompet(String id, String nama) => Dompet(
    id: id,
    nama: nama,
    tipe: TipeDompet.tunai,
    saldoAwal: 0,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
    urutan: 0,
    diarsipkan: false,
    dibuatPada: 0,
    diubahPada: 0,
  );

  Kategori kategori(String id, String nama, String tipe) => Kategori(
    id: id,
    nama: nama,
    tipe: tipe,
    ikon: 'tag',
    warna: 0xFF1E6B4E,
    urutan: 0,
    bawaan: true,
    dibuatPada: 0,
    diubahPada: 0,
  );

  final daftarDompet = [
    dompet('w-tunai', 'Tunai'),
    dompet('w-jago', 'Bank Jago'),
  ];
  final daftarKategori = [
    kategori('k-makan', 'Makan & Minum', TipeTransaksi.pengeluaran),
    kategori('k-gaji', 'Gaji', TipeTransaksi.pemasukan),
  ];

  test('tanpa AI semua kolom tetap terisi dari ucapan', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'beli kopi 25000 tunai makan',
      tipeAwal: TipeTransaksi.pemasukan,
      dompet: daftarDompet,
      kategori: daftarKategori,
    );

    expect(hasil.nominal, 25000);
    expect(hasil.tipe, TipeTransaksi.pengeluaran);
    expect(hasil.walletId, 'w-tunai');
    expect(hasil.categoryId, 'k-makan');
    expect(hasil.catatan, 'Kopi tunai makan');
  });

  test('kategori mengikuti jenis yang disebut, bukan jenis awal form', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'terima gaji lima juta',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: daftarKategori,
    );

    expect(hasil.tipe, TipeTransaksi.pemasukan);
    expect(hasil.categoryId, 'k-gaji');
    expect(hasil.nominal, 5000000);
  });

  test('jawaban AI dipakai lebih dulu bila tersedia', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'kopi tadi pagi',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: daftarKategori,
      ai: (
        nominal: 18000,
        tipe: TipeTransaksi.pengeluaran,
        dompet: 'Jago',
        kategori: 'Makan & Minum',
        catatan: 'Kopi susu',
      ),
    );

    expect(hasil.nominal, 18000);
    expect(hasil.walletId, 'w-jago');
    expect(hasil.categoryId, 'k-makan');
    expect(hasil.catatan, 'Kopi susu');
  });

  test('ucapan tanpa angka tidak menebak nominal', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'jajan di kantin',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: daftarKategori,
    );

    expect(hasil.nominal, isNull);
    expect(hasil.catatan, 'Di kantin');
  });

  test('catatan hanya berisi angka dikembalikan apa adanya', () {
    expect(rapikanCatatan('15000'), '15000');
    expect(rapikanCatatan('   '), isNull);
  });
}
