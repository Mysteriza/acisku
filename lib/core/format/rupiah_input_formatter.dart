import 'package:flutter/services.dart';

import 'rupiah.dart';

/// Menyisipkan titik ribuan saat pengguna mengetik nominal.
///
/// Hanya digit yang diterima. Teks yang ditempel dalam format apa pun
/// dibersihkan lebih dulu, sehingga `Rp 1.000.000` menjadi `1.000.000`.
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter({this.maksDigit = 12});

  /// Batas digit, mengikuti nilai maksimum 999.999.999.999.
  final int maksDigit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digit = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    // Nol di depan dibuang supaya "007" tidak menjadi "0.007".
    digit = digit.replaceFirst(RegExp(r'^0+'), '');
    if (digit.length > maksDigit) {
      digit = digit.substring(0, maksDigit);
    }

    if (digit.isEmpty) {
      // Mengetik "0" tetap ditampilkan sebagai "0", bukan dikosongkan.
      if (newValue.text.contains('0')) {
        return const TextEditingValue(
          text: '0',
          selection: TextSelection.collapsed(offset: 1),
        );
      }
      return const TextEditingValue();
    }

    final teks = formatRupiah(int.parse(digit), denganSimbol: false);
    return TextEditingValue(
      text: teks,
      selection: TextSelection.collapsed(offset: teks.length),
    );
  }
}
