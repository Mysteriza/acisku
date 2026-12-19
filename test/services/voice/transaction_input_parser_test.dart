import 'package:acisku/services/voice/transaction_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('nominal dari kata', () {
    test('lima puluh ribu', () {
      expect(TransactionParser.nominal('makan siang lima puluh ribu'), 50000);
    });

    test('dua juta lima ratus ribu', () {
      expect(
        TransactionParser.nominal('gaji dua juta lima ratus ribu'),
        2500000,
      );
    });

    test('seratus dua puluh lima ribu', () {
      expect(
        TransactionParser.nominal('bayar seratus dua puluh lima ribu'),
        125000,
      );
    });

    test('teks tanpa angka mengembalikan null', () {
      expect(TransactionParser.nominal('belanja di pasar'), isNull);
    });
  });

  group('penyebutan angka yang tidak baku', () {
    // The numbers called one by one after the scale should be counted as
    // digits, not added: "five ones" is 51, not 6.
    test('digit disebut satu per satu setelah ribu', () {
      expect(TransactionParser.nominal('dua puluh ribu lima satu'), 20051);
      expect(TransactionParser.nominal('dua puluh dua ribu tiga lima'), 22035);
    });

    test('nol sebagai penyebut tempat kosong', () {
      expect(TransactionParser.nominal('dua puluh ribu nol lima satu'), 20051);
      expect(
        TransactionParser.nominal('dua puluh ribu nol nol lima satu'),
        20051,
      );
      expect(TransactionParser.nominal('tiga puluh ribu nol lima'), 30005);
    });

    test('campuran ratusan baku dan digit', () {
      expect(
        TransactionParser.nominal('dua puluh ribu lima ratus satu'),
        20501,
      );
      expect(
        TransactionParser.nominal(
          'dua puluh dua ribu tiga ratus sembilan lima',
        ),
        22395,
      );
      expect(
        TransactionParser.nominal('tujuh puluh ribu dua ratus nol lima'),
        70205,
      );
    });

    test('ratusan, ribuan, dan jutaan tetap baku', () {
      expect(
        TransactionParser.nominal(
          'sembilan ratus sembilan puluh sembilan ribu',
        ),
        999000,
      );
      expect(
        TransactionParser.nominal('satu juta dua ratus lima puluh ribu'),
        1250000,
      );
      expect(
        TransactionParser.nominal('dua miliar lima ratus juta'),
        2500000000,
      );
      expect(
        TransactionParser.nominal(
          'tiga juta empat ratus lima puluh enam ribu tujuh ratus delapan '
          'puluh sembilan',
        ),
        3456789,
      );
      expect(TransactionParser.nominal('tujuh belas ribu'), 17000);
    });

    test('digit disebut dulu, baru skalanya', () {
      expect(TransactionParser.nominal('lima satu ribu'), 51000);
      expect(TransactionParser.nominal('dua nol lima ratus'), 20500);
    });

    test('setengah dan koma pada skala', () {
      expect(TransactionParser.nominal('satu setengah juta'), 1500000);
      expect(TransactionParser.nominal('setengah juta'), 500000);
      expect(TransactionParser.nominal('dua koma lima juta'), 2500000);
      expect(TransactionParser.nominal('satu koma dua lima juta'), 1250000);
    });

    test('koma tanpa skala diabaikan karena rupiah tidak berdesimal', () {
      expect(TransactionParser.nominal('dua puluh ribu koma lima'), 20000);
    });

    test('deret digit tanpa skala', () {
      expect(TransactionParser.nominal('nol lima satu'), 51);
      expect(TransactionParser.nominal('dua nol nol lima satu'), 20051);
    });
  });

  group('nominal digit gabungan', () {
    test('angka bersatuan dijumlahkan, bukan diambil terbesar', () {
      expect(TransactionParser.nominal('beli 20 ribu 500'), 20500);
      expect(TransactionParser.nominal('bayar 2 juta 500 ribu'), 2500000);
      expect(
        TransactionParser.nominal('transfer 1 juta 250 ribu 300'),
        1250300,
      );
    });

    test('angka tanpa satuan tetap memakai yang terbesar', () {
      expect(TransactionParser.nominal('beli 2 kopi 20 ribu'), 20000);
    });
  });

  group('masukan kacau tidak melempar galat', () {
    // Speech comes from outside the application: a very long series of digits or a scale
    // repeated ones should not make the parser throw, just `null`.
    test('deret digit sangat panjang diabaikan', () {
      expect(TransactionParser.nominal('bayar ${'9' * 400}'), isNull);
    });

    test('skala yang diulang berkali-kali diabaikan', () {
      expect(
        TransactionParser.nominal('sembilan ratus miliar miliar miliar miliar'),
        isNull,
      );
    });
  });

  group('nominal dari digit', () {
    test('angka polos', () {
      expect(TransactionParser.nominal('belanja 250000 di indomaret'), 250000);
    });

    test('angka bertitik', () {
      expect(TransactionParser.nominal('transfer 1.250.000'), 1250000);
    });

    test('angka terpanjang yang menang', () {
      expect(TransactionParser.nominal('beli 2 kopi 25000'), 25000);
    });

    test('satuan singkat ikut dikalikan', () {
      expect(TransactionParser.nominal('beli kopi 25rb'), 25000);
      expect(TransactionParser.nominal('bayar 15 ribu'), 15000);
      expect(TransactionParser.nominal('transfer 20k'), 20000);
      expect(TransactionParser.nominal('beli hp 2jt'), 2000000);
    });

    test('pecahan dengan satuan', () {
      expect(TransactionParser.nominal('transfer 1,5jt'), 1500000);
      expect(TransactionParser.nominal('bayar 2.5 juta'), 2500000);
    });
  });

  group('cocokNama', () {
    test('menemukan nama kategori yang disebut', () {
      expect(
        TransactionParser.suitableName('beli makanan kucing', [
          'Transportasi',
          'Makanan',
        ]),
        'Makanan',
      );
    });

    test('null bila tidak ada yang cocok', () {
      expect(
        TransactionParser.suitableName('makan siang', ['Transportasi']),
        isNull,
      );
    });
  });

  group('tipe', () {
    test('kata belanja dianggap pengeluaran', () {
      expect(TransactionParser.tipe('beli kopi 25000'), 'pengeluaran');
    });

    test('kata terima dianggap pemasukan', () {
      expect(TransactionParser.tipe('terima gaji 5 juta'), 'pemasukan');
    });

    test('kata masuk menang atas kata keluar yang tidak ada', () {
      expect(TransactionParser.tipe('dapat bonus 500 ribu'), 'pemasukan');
    });

    test('tanpa kata penanda mengembalikan null', () {
      expect(TransactionParser.tipe('kopi 25000'), isNull);
    });
  });
}
