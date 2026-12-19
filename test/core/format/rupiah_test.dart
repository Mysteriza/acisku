import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/format/rupiah_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Run the formatter as `TextField` does.
String apply(String input) {
  const formatter = RupiahInputFormatter();
  final results = formatter.formatEditUpdate(
    const TextEditingValue(),
    TextEditingValue(
      text: input,
      selection: TextSelection.collapsed(offset: input.length),
    ),
  );
  return results.text;
}

void main() {
  group('formatRupiah', () {
    test('memakai titik ribuan dan tanpa desimal', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(1000000), 'Rp1.000.000');
      expect(formatRupiah(999999999999), 'Rp999.999.999.999');
      expect(formatRupiah(-25000), '-Rp25.000');
      expect(formatRupiah(1000000, withSymbol: false), '1.000.000');
    });

    test('bertanda eksplisit untuk daftar transaksi', () {
      expect(formatRupiahMarked(25000, income: true), '+Rp25.000');
      expect(formatRupiahMarked(9500, income: false), '-Rp9.500');
    });
  });

  group('parseRupiah', () {
    test('menerima simbol, spasi, dan titik', () {
      expect(parseRupiah('Rp 1.000.000'), 1000000);
      expect(parseRupiah('1.000.000'), 1000000);
      expect(parseRupiah('1000000'), 1000000);
    });

    test('mengembalikan null untuk masukan tanpa digit', () {
      expect(parseRupiah(''), isNull);
      expect(parseRupiah('abc'), isNull);
      expect(parseRupiah('Rp '), isNull);
    });
  });

  group('RupiahInputFormatter', () {
    test('menyisipkan titik setiap tiga angka', () {
      expect(apply('1'), '1');
      expect(apply('1000'), '1.000');
      expect(apply('1000000'), '1.000.000');
    });

    test('membersihkan teks yang ditempel', () {
      expect(apply('Rp 1.000.000'), '1.000.000');
      expect(apply('1 000 000'), '1.000.000');
    });

    test('menolak digit melebihi batas', () {
      expect(apply('1234567890123'), '123.456.789.012');
    });

    test('nol kosong tetap dapat diketik', () {
      expect(apply('0'), '0');
      expect(apply('05'), '5');
    });
  });
}
