import 'package:acisku/services/voice/transaksi_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('nominal dari kata', () {
    test('lima puluh ribu', () {
      expect(TransaksiParser.nominal('makan siang lima puluh ribu'), 50000);
    });

    test('dua juta lima ratus ribu', () {
      expect(TransaksiParser.nominal('gaji dua juta lima ratus ribu'), 2500000);
    });

    test('seratus dua puluh lima ribu', () {
      expect(
        TransaksiParser.nominal('bayar seratus dua puluh lima ribu'),
        125000,
      );
    });

    test('teks tanpa angka mengembalikan null', () {
      expect(TransaksiParser.nominal('belanja di pasar'), isNull);
    });
  });

  group('penyebutan angka yang tidak baku', () {
    // Angka yang disebut satu per satu setelah skala harus dihitung sebagai
    // digit, bukan dijumlahkan: "lima satu" adalah 51, bukan 6.
    test('digit disebut satu per satu setelah ribu', () {
      expect(TransaksiParser.nominal('dua puluh ribu lima satu'), 20051);
      expect(TransaksiParser.nominal('dua puluh dua ribu tiga lima'), 22035);
    });

    test('nol sebagai penyebut tempat kosong', () {
      expect(TransaksiParser.nominal('dua puluh ribu nol lima satu'), 20051);
      expect(
        TransaksiParser.nominal('dua puluh ribu nol nol lima satu'),
        20051,
      );
      expect(TransaksiParser.nominal('tiga puluh ribu nol lima'), 30005);
    });

    test('campuran ratusan baku dan digit', () {
      expect(TransaksiParser.nominal('dua puluh ribu lima ratus satu'), 20501);
      expect(
        TransaksiParser.nominal('dua puluh dua ribu tiga ratus sembilan lima'),
        22395,
      );
      expect(
        TransaksiParser.nominal('tujuh puluh ribu dua ratus nol lima'),
        70205,
      );
    });

    test('ratusan, ribuan, dan jutaan tetap baku', () {
      expect(
        TransaksiParser.nominal('sembilan ratus sembilan puluh sembilan ribu'),
        999000,
      );
      expect(
        TransaksiParser.nominal('satu juta dua ratus lima puluh ribu'),
        1250000,
      );
      expect(TransaksiParser.nominal('dua miliar lima ratus juta'), 2500000000);
      expect(
        TransaksiParser.nominal(
          'tiga juta empat ratus lima puluh enam ribu tujuh ratus delapan '
          'puluh sembilan',
        ),
        3456789,
      );
      expect(TransaksiParser.nominal('tujuh belas ribu'), 17000);
    });

    test('digit disebut dulu, baru skalanya', () {
      expect(TransaksiParser.nominal('lima satu ribu'), 51000);
      expect(TransaksiParser.nominal('dua nol lima ratus'), 20500);
    });

    test('setengah dan koma pada skala', () {
      expect(TransaksiParser.nominal('satu setengah juta'), 1500000);
      expect(TransaksiParser.nominal('setengah juta'), 500000);
      expect(TransaksiParser.nominal('dua koma lima juta'), 2500000);
      expect(TransaksiParser.nominal('satu koma dua lima juta'), 1250000);
    });

    test('koma tanpa skala diabaikan karena rupiah tidak berdesimal', () {
      expect(TransaksiParser.nominal('dua puluh ribu koma lima'), 20000);
    });

    test('deret digit tanpa skala', () {
      expect(TransaksiParser.nominal('nol lima satu'), 51);
      expect(TransaksiParser.nominal('dua nol nol lima satu'), 20051);
    });
  });

  group('nominal digit gabungan', () {
    test('angka bersatuan dijumlahkan, bukan diambil terbesar', () {
      expect(TransaksiParser.nominal('beli 20 ribu 500'), 20500);
      expect(TransaksiParser.nominal('bayar 2 juta 500 ribu'), 2500000);
      expect(TransaksiParser.nominal('transfer 1 juta 250 ribu 300'), 1250300);
    });

    test('angka tanpa satuan tetap memakai yang terbesar', () {
      expect(TransaksiParser.nominal('beli 2 kopi 20 ribu'), 20000);
    });
  });

  group('masukan kacau tidak melempar galat', () {
    // Ucapan berasal dari luar aplikasi: deret digit sangat panjang atau skala
    // yang diulang tidak boleh membuat parser melempar, cukup `null`.
    test('deret digit sangat panjang diabaikan', () {
      expect(TransaksiParser.nominal('bayar ${'9' * 400}'), isNull);
    });

    test('skala yang diulang berkali-kali diabaikan', () {
      expect(
        TransaksiParser.nominal('sembilan ratus miliar miliar miliar miliar'),
        isNull,
      );
    });
  });

  group('nominal dari digit', () {
    test('angka polos', () {
      expect(TransaksiParser.nominal('belanja 250000 di indomaret'), 250000);
    });

    test('angka bertitik', () {
      expect(TransaksiParser.nominal('transfer 1.250.000'), 1250000);
    });

    test('angka terpanjang yang menang', () {
      expect(TransaksiParser.nominal('beli 2 kopi 25000'), 25000);
    });

    test('satuan singkat ikut dikalikan', () {
      expect(TransaksiParser.nominal('beli kopi 25rb'), 25000);
      expect(TransaksiParser.nominal('bayar 15 ribu'), 15000);
      expect(TransaksiParser.nominal('transfer 20k'), 20000);
      expect(TransaksiParser.nominal('beli hp 2jt'), 2000000);
    });

    test('pecahan dengan satuan', () {
      expect(TransaksiParser.nominal('transfer 1,5jt'), 1500000);
      expect(TransaksiParser.nominal('bayar 2.5 juta'), 2500000);
    });
  });

  group('cocokNama', () {
    test('menemukan nama kategori yang disebut', () {
      expect(
        TransaksiParser.cocokNama('beli makanan kucing', [
          'Transportasi',
          'Makanan',
        ]),
        'Makanan',
      );
    });

    test('null bila tidak ada yang cocok', () {
      expect(
        TransaksiParser.cocokNama('makan siang', ['Transportasi']),
        isNull,
      );
    });
  });

  group('tipe', () {
    test('kata belanja dianggap pengeluaran', () {
      expect(TransaksiParser.tipe('beli kopi 25000'), 'pengeluaran');
    });

    test('kata terima dianggap pemasukan', () {
      expect(TransaksiParser.tipe('terima gaji 5 juta'), 'pemasukan');
    });

    test('kata masuk menang atas kata keluar yang tidak ada', () {
      expect(TransaksiParser.tipe('dapat bonus 500 ribu'), 'pemasukan');
    });

    test('tanpa kata penanda mengembalikan null', () {
      expect(TransaksiParser.tipe('kopi 25000'), isNull);
    });
  });
}
