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
    // Nama dompet yang sudah terpakai dibuang dari catatan, dan tiap kata
    // diberi huruf besar karena ini ucapan mentah.
    expect(hasil.catatan, 'Kopi Makan');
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

  test('ucapan tanpa AI tetap mengisi semua kolom', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'jajan kopi 18rb pake bank jago',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: daftarKategori,
    );

    expect(hasil.nominal, 18000);
    expect(hasil.walletId, 'w-jago');
    // Kata "kopi" menunjuk kategori Makan & Minum tanpa bantuan AI.
    expect(hasil.categoryId, 'k-makan');
    expect(hasil.catatan, 'Kopi');
  });

  test('kata kunci khas mengisi kategori bawaan', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'isi bensin 50rb pake tunai',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: [
        ...daftarKategori,
        kategori('k-trans', 'Transportasi', TipeTransaksi.pengeluaran),
      ],
    );

    expect(hasil.categoryId, 'k-trans');
    expect(hasil.nominal, 50000);
  });

  test('dompet setelah kata dari/ke menang walau ada dua dompet', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'beli kopi 20rb dari tunai bukan bank jago',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: daftarKategori,
    );

    expect(hasil.walletId, 'w-tunai');
  });

  group('kategori dipelajari dari riwayat catatan', () {
    final kategoriRiwayat = [
      kategori('k-makan', 'Makan & Minum', TipeTransaksi.pengeluaran),
      kategori('k-trans', 'Transportasi', TipeTransaksi.pengeluaran),
    ];

    test('ucapan tanpa kata kunci tetap dapat kategori dari catatan', () {
      // "lakban" tidak ada di kamus kata kunci, tetapi pernah dicatat dengan
      // kategori Makan & Minum — itulah yang dipakai.
      final hasil = tafsirkanUcapan(
        transkrip: 'beli lakban 17000 pake tunai',
        tipeAwal: TipeTransaksi.pengeluaran,
        dompet: daftarDompet,
        kategori: kategoriRiwayat,
        kategoriCatatan: {'lakban': 'k-makan'},
      );

      expect(hasil.catatan, 'Lakban');
      expect(hasil.categoryId, 'k-makan');
    });

    test('kata kunci bawaan menang atas riwayat', () {
      final hasil = tafsirkanUcapan(
        transkrip: 'isi bensin 50rb pake tunai',
        tipeAwal: TipeTransaksi.pengeluaran,
        dompet: daftarDompet,
        kategori: kategoriRiwayat,
        // Riwayat keliru mengingat "bensin" sebagai Makan & Minum.
        kategoriCatatan: {'bensin': 'k-makan'},
      );

      expect(hasil.categoryId, 'k-trans');
    });

    test('riwayat yang kategorinya sudah tidak ada diabaikan', () {
      final hasil = tafsirkanUcapan(
        transkrip: 'beli lakban 17000 pake tunai',
        tipeAwal: TipeTransaksi.pengeluaran,
        dompet: daftarDompet,
        kategori: kategoriRiwayat,
        kategoriCatatan: {'lakban': 'k-sudah-dihapus'},
      );

      expect(hasil.categoryId, isNull);
    });

    test('riwayat tidak dipakai untuk jenis transaksi lain', () {
      final hasil = tafsirkanUcapan(
        transkrip: 'dapet lakban 17000 ke tunai',
        tipeAwal: TipeTransaksi.pemasukan,
        dompet: daftarDompet,
        // Kategori Makan & Minum hanya ada untuk pengeluaran.
        kategori: kategoriRiwayat,
        kategoriCatatan: {'lakban': 'k-makan'},
      );

      expect(hasil.tipe, TipeTransaksi.pemasukan);
      expect(hasil.categoryId, isNull);
    });
  });

  test('ucapan tanpa angka tidak menebak nominal', () {
    final hasil = tafsirkanUcapan(
      transkrip: 'jajan di kantin',
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: daftarDompet,
      kategori: daftarKategori,
    );

    expect(hasil.nominal, isNull);
    // Kata depan "di" dibuang, jadi catatannya nama tempatnya saja.
    expect(hasil.catatan, 'Kantin');
  });

  test('catatan hanya berisi angka dikembalikan apa adanya', () {
    expect(rapikanCatatan('15000'), '15000');
    expect(rapikanCatatan('   '), isNull);
  });

  group('catatan dari ucapan', () {
    String? catatanDari(String ucapan, {List<String> tersimpan = const []}) =>
        tafsirkanUcapan(
          transkrip: ucapan,
          tipeAwal: TipeTransaksi.pengeluaran,
          dompet: daftarDompet,
          kategori: daftarKategori,
          catatanTersimpan: tersimpan,
        ).catatan;

    test('salah ketik kecil memakai ejaan catatan lama', () {
      // Pengenal suara kadang menulis "kwetiaw"; catatan lama "Kwetiau" dipakai
      // supaya riwayat tidak terbelah dua ejaan untuk hal yang sama.
      expect(
        catatanDari('beli kwetiaw 17000 pake tunai', tersimpan: ['Kwetiau']),
        'Kwetiau',
      );
      expect(
        catatanDari('beli ayam sabanaa 15000', tersimpan: ['Ayam Sabana']),
        'Ayam Sabana',
      );
    });

    test('catatan yang benar-benar lain tidak dipaksa cocok', () {
      // "Kopi" dan "Koperasi" berjarak jauh; keduanya catatan berbeda dan tidak
      // boleh saling menimpa hanya karena hurufnya mirip.
      expect(
        catatanDari('beli koperasi 50000', tersimpan: ['Kopi']),
        'Koperasi',
      );
      expect(catatanDari('beli es 5000', tersimpan: ['Teh']), 'Es');
    });

    test('contoh pemilik aplikasi menjadi catatan pendek', () {
      // "beli makan ayam sabana 15000 dari bank jago" → "Ayam Sabana"
      expect(
        catatanDari('beli makan ayam sabana 15000 dari bank jago'),
        'Ayam Sabana',
      );
      expect(catatanDari('beli jajan cakwe 7000 pake bank jago'), 'Cakwe');
      expect(
        catatanDari('bayar langganan Spotify 25000 pake bank jago'),
        'Langganan Spotify',
      );
      expect(catatanDari('nerima uang dari ayah 1000000 ke bank jago'), 'Ayah');
      expect(catatanDari('dapet uang saku 250000 ke bank jago'), 'Saku');
    });

    test('catatan lama yang cocok dipakai ulang', () {
      expect(
        catatanDari(
          'beli makan ayam sabana 15000 dari bank jago',
          tersimpan: ['Ayam Sabana', 'Kopi susu'],
        ),
        'Ayam Sabana',
      );
    });

    test('ejaan lama menang walau ucapan memakai huruf kecil', () {
      expect(
        catatanDari(
          'beli jajan cakwe 7000 pake bank jago',
          tersimpan: ['Cakwe Medan'],
        ),
        'Cakwe Medan',
      );
    });

    test('catatan ejaan lama dipertahankan dari pilihan tersimpan', () {
      final hasil = tafsirkanUcapan(
        transkrip: 'kopi susu 18rb pake bank jago',
        tipeAwal: TipeTransaksi.pengeluaran,
        dompet: daftarDompet,
        kategori: daftarKategori,
        catatanTersimpan: const ['Kopi Susu Gula Aren'],
      );

      expect(hasil.catatan, 'Kopi Susu Gula Aren');
    });

    test('nama dompet di ucapan tidak masuk catatan', () {
      expect(rapikanCatatan('kopi jago', namaDompet: ['Bank Jago']), 'Kopi');
    });

    test('awalan Rp ikut terbuang, bukan jadi catatan', () {
      // Pengenal suara sering menulis nominal sebagai "Rp17000"; angkanya
      // dibuang untuk kolom nominal, "Rp"-nya jangan tertinggal di catatan.
      expect(
        catatanDari('beli makan ayam alibaba Rp17000 pakai tunai'),
        'Ayam Alibaba',
      );
      expect(catatanDari('bayar parkir Rp. 5000 pake tunai'), 'Parkir');
      expect(catatanDari('jajan kopi IDR 18000 pake bank jago'), 'Kopi');
      expect(rapikanCatatan('Rp 20000'), 'Rp 20000');
    });
  });

  group('ucapan transfer', () {
    final dompetTransfer = [
      dompet('w-tunai', 'Tunai'),
      dompet('w-jago', 'Bank Jago'),
      dompet('w-bri', 'BRI'),
    ];

    TafsirTransaksi tafsir(String ucapan) => tafsirkanUcapan(
      transkrip: ucapan,
      tipeAwal: TipeTransaksi.pengeluaran,
      dompet: dompetTransfer,
      kategori: daftarKategori,
    );

    test('empat variasi contoh pemilik aplikasi terbaca sebagai transfer', () {
      final contoh = {
        'transfer 50000 dari bank jago ke tunai': (
          dari: 'w-jago',
          ke: 'w-tunai',
          nominal: 50000,
        ),
        'transfer 12000 dari tunai ke BRI': (
          dari: 'w-tunai',
          ke: 'w-bri',
          nominal: 12000,
        ),
        '25000 ditransfer dari BRI ke bank jago': (
          dari: 'w-bri',
          ke: 'w-jago',
          nominal: 25000,
        ),
        'dari bank jago ke tunai ditransfer 30000': (
          dari: 'w-jago',
          ke: 'w-tunai',
          nominal: 30000,
        ),
      };

      for (final baris in contoh.entries) {
        final hasil = tafsir(baris.key);
        expect(hasil.transfer, isTrue, reason: baris.key);
        expect(hasil.dompetDariId, baris.value.dari, reason: baris.key);
        expect(hasil.dompetKeId, baris.value.ke, reason: baris.key);
        expect(hasil.nominal, baris.value.nominal, reason: baris.key);
        // Kalimatnya hanya perintah, jadi tidak ada catatan yang perlu diisi.
        expect(hasil.catatan, isNull, reason: baris.key);
        // Transfer tidak punya kategori.
        expect(hasil.categoryId, isNull, reason: baris.key);
      }
    });

    test('kata transfer menang atas kata kerja lain di kalimat', () {
      final hasil = tafsir('bayar 40000 transfer dari tunai ke BRI');

      expect(hasil.transfer, isTrue);
      expect(hasil.dompetDariId, 'w-tunai');
      expect(hasil.dompetKeId, 'w-bri');
      expect(hasil.categoryId, isNull);
    });

    test('nominal bersatuan singkat terbaca pada transfer', () {
      expect(tafsir('transfer 25rb dari tunai ke BRI').nominal, 25000);
      expect(tafsir('transfer 1,5jt dari bank jago ke BRI').nominal, 1500000);
    });

    test('transfer dengan keterangan tetap menyimpan catatannya', () {
      final hasil = tafsir('transfer 75000 dari bank jago ke tunai buat kos');

      expect(hasil.transfer, isTrue);
      expect(hasil.catatan, 'Kos');
    });

    test('ucapan tanpa kata transfer tetap pengeluaran', () {
      final hasil = tafsir('beli kopi 25000 pake tunai');

      expect(hasil.transfer, isFalse);
      expect(hasil.walletId, 'w-tunai');
    });
  });
}
