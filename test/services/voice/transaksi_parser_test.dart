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
