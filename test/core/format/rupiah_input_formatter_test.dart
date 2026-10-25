import 'package:acisku/core/format/rupiah_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _nilai(String teks) =>
    TextEditingValue(text: teks, selection: TextSelection.collapsed(offset: teks.length));

String _format(String lama, String baru) {
  const formatter = RupiahInputFormatter();
  return formatter
      .formatEditUpdate(_nilai(lama), _nilai(baru))
      .text;
}

void main() {
  test('menyisipkan titik ribuan saat mengetik', () {
    expect(_format('', '1000'), '1.000');
  });

  test('menghapus karakter pada titik tidak menyisakan titik yatim', () {
    expect(_format('1.000', '1000'), '1.000');
    expect(_format('1.000', '1.00'), '100');
  });

  test('membuang nol di depan', () {
    expect(_format('', '007'), '7');
  });

  test('mengetik nol tetap menampilkan nol', () {
    expect(_format('', '0'), '0');
  });

  test('membatasi dua belas digit', () {
    expect(_format('', '1234567890123'), '123.456.789.012');
  });

  test('teks yang ditempel dibersihkan lebih dulu', () {
    expect(_format('', 'Rp 1.000.000'), '1.000.000');
  });
}
