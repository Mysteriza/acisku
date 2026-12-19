import 'package:flutter/services.dart';

import 'format.dart';

/// Inserts a thousand dot when the user types the amount.
///
/// Only digits are accepted. Pasted text in any format
/// cleaned first, so that `Rp 1.000.000` becomes `1.000.000`.
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter({this.maxDigit = 12});

  /// Digit limit, follows a maximum value of 999,999,999,999.
  final int maxDigit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digit = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    // The leading zero is removed so that "007" does not become "0.007".
    digit = digit.replaceFirst(RegExp(r'^0+'), '');
    if (digit.length > maxDigit) {
      digit = digit.substring(0, maxDigit);
    }

    if (digit.isEmpty) {
      // Typing "0" still displays as "0", not blank.
      if (newValue.text.contains('0')) {
        return const TextEditingValue(
          text: '0',
          selection: TextSelection.collapsed(offset: 1),
        );
      }
      return const TextEditingValue();
    }

    final text = formatRupiah(int.parse(digit), withSymbol: false);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
