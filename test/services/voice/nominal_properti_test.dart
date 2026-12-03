import 'dart:math';

import 'package:acisku/core/format/format.dart';
import 'package:acisku/services/notifications/penafsir_bank.dart';
import 'package:acisku/services/voice/transaksi_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uji sifat (property test) untuk pembaca nominal.
///
/// Ucapan pengenal suara dan teks notifikasi bank datang dari luar: panjangnya
/// tak terbatas dan isinya bisa kacau. Yang harus selalu benar, apa pun
/// masukannya:
///
/// 1. tidak melempar galat,
/// 2. hasilnya `null` atau bilangan positif yang masuk akal,
/// 3. tidak pernah melewati batas yang dipakai aplikasi (1e15),
/// 4. hasil yang sama selalu keluar untuk masukan yang sama.
///
/// Uji contoh per contoh sudah ada di berkas lain; uji ini menutup celah
/// gabungan yang tidak terpikirkan saat menulis contoh.
void main() {
  /// Benih tetap supaya kegagalan bisa diulang persis, bukan acak tiap jalan.
  const benih = 20261109;

  /// Potongan kata yang sering muncul di ucapan dan notifikasi bank.
  const kosakata = [
    'nol',
    'satu',
    'dua',
    'tiga',
    'empat',
    'lima',
    'enam',
    'tujuh',
    'delapan',
    'sembilan',
    'sepuluh',
    'sebelas',
    'seratus',
    'seribu',
    'setengah',
    'koma',
    'ribu',
    'juta',
    'miliar',
    'triliun',
    'Rp',
    'rp',
    'rb',
    'k',
    'rb.',
    '000',
    '15000',
    '1.500.000',
    '—',
    '..',
    'miliar miliar',
    '99999999999999999999',
  ];

  String acak(Random r, int kata) {
    final bagian = [
      for (var i = 0; i < kata; i++) kosakata[r.nextInt(kosakata.length)],
    ];
    return bagian.join(' ');
  }

  test('parser ucapan tidak melempar dan hasilnya selalu masuk akal', () {
    final r = Random(benih);
    for (var i = 0; i < 3000; i++) {
      final teks = acak(r, 1 + r.nextInt(8));
      final hasil = TransaksiParser.nominal(teks);

      expect(
        hasil,
        anyOf(isNull, predicate<int>((n) => n > 0)),
        reason: 'nominal nol atau negatif tidak boleh lolos: "$teks"',
      );
      if (hasil != null) {
        expect(
          hasil,
          lessThanOrEqualTo(1000000000000000),
          reason: 'melewati batas 1e15: "$teks"',
        );
      }
    }
  });

  test('penafsir notifikasi bank tidak melempar pada teks kacau', () {
    final r = Random(benih + 1);
    for (var i = 0; i < 2000; i++) {
      final teks = acak(r, 1 + r.nextInt(10));
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'JAGO',
        judul: 'Transaksi',
        teks: teks,
      );
      if (hasil != null) {
        expect(hasil.nominal, greaterThan(0), reason: 'teks: "$teks"');
      }
    }
  });

  test('masukan yang sama selalu menghasilkan nominal yang sama', () {
    final r = Random(benih + 2);
    for (var i = 0; i < 500; i++) {
      final teks = acak(r, 1 + r.nextInt(6));
      expect(TransaksiParser.nominal(teks), TransaksiParser.nominal(teks));
    }
  });

  test('teks tanpa angka dan tanpa kata skala menghasilkan null', () {
    for (final teks in ['', '   ', 'beli', '———', 'rb k']) {
      expect(TransaksiParser.nominal(teks), isNull, reason: '"$teks"');
    }
  });

  test('kata skala tanpa angka dibaca sebagai satu kali skala itu', () {
    // "juta" saja berarti satu juta; ini perilaku yang disengaja, bukan
    // kebetulan — dicatat di sini supaya tidak berubah diam-diam.
    expect(TransaksiParser.nominal('juta'), 1000000);
    expect(TransaksiParser.nominal('ribu'), 1000);
  });

  test('nominal hasil ucapan bisa diformat tanpa kehilangan digit', () {
    final r = Random(benih + 3);
    for (var i = 0; i < 800; i++) {
      final teks = acak(r, 1 + r.nextInt(6));
      final nominal = TransaksiParser.nominal(teks);
      if (nominal == null) continue;

      final rupiah = formatRupiah(nominal);
      expect(rupiah.startsWith('Rp'), isTrue, reason: 'teks: "$teks"');
      expect(
        rupiah.contains('...') || rupiah.contains('…'),
        isFalse,
        reason: 'nominal tidak boleh terpotong: "$teks"',
      );
      // Digit pada hasil format harus sama banyaknya dengan nominalnya.
      final digit = rupiah.replaceAll(RegExp(r'[^0-9]'), '');
      expect(digit, nominal.toString(), reason: 'teks: "$teks"');
    }
  });
}
