import 'dart:math';

import 'package:acisku/core/format/format.dart';
import 'package:acisku/services/notifications/bank_parser.dart';
import 'package:acisku/services/voice/transaction_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Property test for amount readers.
///
/// Voice recognition speech and bank notification text come from outside: the length
/// unlimited and the contents can be chaotic. That must always be true, no matter what
/// input:
///
/// 1. do not throw errors,
/// 2. the result is `null` or a reasonable positive number,
/// 3. never exceed the limit used by the application (1e15),
/// 4. The same result always comes out for the same input.
///
/// The sample-by-example test is already in another file; this test closes the gap
/// a combination that I didn't think of when writing the example.
void main() {
  /// The seed is fixed so that failure can be repeated exactly, not randomly every time.
  const seed = 20261109;

  /// Pieces of words that often appear in bank statements and notifications.
  const vocabulary = [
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

  String random(Random r, int word) {
    final part = [
      for (var i = 0; i < word; i++) vocabulary[r.nextInt(vocabulary.length)],
    ];
    return part.join(' ');
  }

  test('parser ucapan tidak melempar dan hasilnya selalu masuk akal', () {
    final r = Random(seed);
    for (var i = 0; i < 3000; i++) {
      final text = random(r, 1 + r.nextInt(8));
      final results = TransactionParser.amount(text);

      expect(
        results,
        anyOf(isNull, predicate<int>((n) => n > 0)),
        reason: 'amount nol atau negatif tidak boleh lolos: "$text"',
      );
      if (results != null) {
        expect(
          results,
          lessThanOrEqualTo(1000000000000000),
          reason: 'melewati batas 1e15: "$text"',
        );
      }
    }
  });

  test('penafsir notifikasi bank tidak melempar pada teks kacau', () {
    final r = Random(seed + 1);
    for (var i = 0; i < 2000; i++) {
      final text = random(r, 1 + r.nextInt(10));
      final results = ParserBank.parse(
        app: 'JAGO',
        title: 'Transaksi',
        text: text,
      );
      if (results != null) {
        expect(results.amount, greaterThan(0), reason: 'teks: "$text"');
      }
    }
  });

  test('masukan yang sama selalu menghasilkan amount yang sama', () {
    final r = Random(seed + 2);
    for (var i = 0; i < 500; i++) {
      final text = random(r, 1 + r.nextInt(6));
      expect(TransactionParser.amount(text), TransactionParser.amount(text));
    }
  });

  test('teks tanpa angka dan tanpa kata skala menghasilkan null', () {
    for (final text in ['', '   ', 'beli', '———', 'rb k']) {
      expect(TransactionParser.amount(text), isNull, reason: '"$text"');
    }
  });

  test('kata skala tanpa angka dibaca sebagai satu kali skala itu', () {
    // "million" alone means one million; this is intentional behavior, isn't it
    // coincidence — noted here so that it doesn't change on the sly.
    expect(TransactionParser.amount('juta'), 1000000);
    expect(TransactionParser.amount('ribu'), 1000);
  });

  test('amount hasil ucapan bisa diformat tanpa kehilangan digit', () {
    final r = Random(seed + 3);
    for (var i = 0; i < 800; i++) {
      final text = random(r, 1 + r.nextInt(6));
      final amount = TransactionParser.amount(text);
      if (amount == null) continue;

      final formatted = formatRupiah(amount);
      expect(formatted.startsWith('Rp'), isTrue, reason: 'teks: "$text"');
      expect(
        formatted.contains('...') || formatted.contains('…'),
        isFalse,
        reason: 'amount tidak boleh terpotong: "$text"',
      );
      // The number of digits in the format result must be the same as the amount value.
      final digit = formatted.replaceAll(RegExp(r'[^0-9]'), '');
      expect(digit, amount.toString(), reason: 'teks: "$text"');
    }
  });
}
