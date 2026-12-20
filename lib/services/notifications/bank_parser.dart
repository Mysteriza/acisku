import 'dart:convert';

import '../../core/db/app_database.dart';
import '../../core/db/tables.dart';

/// Candidate transactions resulting from reading bank notifications.
///
/// The amount value and type of transaction are certain; categories and notes remain affairs
/// user. [doubt] marks the type of transaction that is **guessed** because of the text
/// the notification doesn't mention the direction — the form then prompts the user
/// check it before saving.
class CandidateBank {
  const CandidateBank({
    required this.app,
    required this.amount,
    required this.type,
    this.counterparty,
    this.doubtful = false,
  });

  /// Bank name as written in the notification: `Jago`, `BRI`.
  final String app;
  final int amount;

  /// The value is [TransactionType], not `masuk`/`keluar`.
  final String type;

  /// Oppose the transaction if the text says ("to TIANLALA HERO").
  final String? counterparty;
  final bool doubtful;

  bool get income => type == TransactionType.income;

  /// Keyword to match this bank to the user's wallet name.
  ///
  /// Matched to wallet name, not to a fixed table: user is free to name
  /// the wallet is "Jago", "Jago Bank", or "JAGO Pocket". If there's no one
  /// match, the form is left without a selected wallet.
  List<String> get walletKeyWords => switch (app.toUpperCase()) {
    'JAGO' => const ['jago'],
    'BRI' => const ['bri', 'brimo'],
    _ => [app.toLowerCase()],
  };

  /// A wallet that represents this bank, if only one matches.
  ///
  /// Two similarly named wallets ("BRI" and "BRI Gaji") make the choice no
  /// sure, so it's better to leave it empty than to guess the wrong wallet.
  String? walletSuitable(List<Wallet> list) {
    final key = walletKeyWords;
    final suitable = [
      for (final d in list)
        if (key.any((k) => d.name.toLowerCase().contains(k))) d,
    ];
    return suitable.length == 1 ? suitable.single.id : null;
  }

  /// Reads candidates from JSON written `BankNotificationService` (Kotlin).
  ///
  /// The value crosses the processing line, so it is strictly checked: corrupted JSON or
  /// wrong type is considered no candidate, instead of throwing an error.
  static CandidateBank? fromJson(String raw) {
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return null;

      final app = data['app'];
      final amount = data['amount'];
      final type = data['type'];
      if (app is! String || app.isEmpty) return null;
      if (amount is! num || amount <= 0) return null;

      final counterparty = data['counterparty'];
      // This value ends up in the note field which is limited to 200 characters, so
      // cut here too: long data from outside the process is not trusted.
      final name = counterparty is String ? counterparty.trim() : '';
      return CandidateBank(
        app: app,
        amount: amount.toInt(),
        type: type == TransactionType.income
            ? TransactionType.income
            : TransactionType.expense,
        counterparty: name.isEmpty
            ? null
            : (name.length > 80 ? name.substring(0, 80) : name),
        doubtful: data['doubtful'] == true,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Bank notification text interpreter.
///
/// Used as the source of truth for the form. Kotlin Version
/// (`BankNotificationService`) uses the same rules, but only for
/// decide whether to display offers when the app is closed.
abstract final class ParserBank {
  /// `Rp39.000`, `Rp 39.000`, `Rp. 39.000`, `Rp50.000,00`.
  static final RegExp _amountPattern = RegExp(
    r'Rp\.?\s?(\d[\d.,]*)',
    caseSensitive: false,
  );

  /// The prefix that indicates the number after it is **balance**, not amount
  /// transaction.
  ///
  /// BRI notifications can contain both ("Funds Rp. 750 out... Balance
  /// Rp1,234,567"); taking the first number without looking at the context would be wrong
  /// in a format that prioritizes balance.
  static const List<String> _markerBalance = ['saldo', 'sisa saldo'];

  /// A word that indicates outgoing money. "pay" is the form used
  /// Jago: "You have paid IDR 39,000 to TIANLALA PAHLAWAN." "out"
  /// used by BRI: "IDR 750 funds came out of the account...".
  static const List<String> _outflowWords = [
    'membayar',
    'pembayaran',
    'debit',
    'keluar',
    'penarikan',
    'tarik tunai',
    'mengirim',
    'transfer ke',
    'belanja',
    'bayar',
  ];

  /// Words indicating incoming money: "You received IDR 20,000 from GoPay."
  /// (Jago) and "IDR 750 funds entered the account ..." (BRI).
  static const List<String> _inflowWords = [
    'menerima',
    'diterima',
    'kredit',
    'masuk',
  ];

  /// The word mentions **the action of adding to the balance**, not the direction of the money.
  ///
  /// "Top up" appears in two opposite directions: adding to the e-wallet balance
  /// use money from this account (out), while top up this account
  /// from another bank means money is coming in. That's why this word was deliberately separated
  /// from [_wordEntry]; the direction is read from the preposition, see [_direction].
  static const List<String> _addBalanceWords = [
    'top up',
    'topup',
    'isi saldo',
    'tambah saldo',
  ];

  /// The prefix that makes up the "opponent name" is not actually the name of the person or shop.
  ///
  /// BRI writes "enter account 1192...", and the account number is not the opposite one
  /// transaction — it is better to leave the note column blank.
  static const List<String> _prefixNotCounterparty = [
    'rekening',
    'akun',
    'nomor',
  ];

  /// Read one notification. `null` means not a transaction notification.
  static CandidateBank? parse({
    required String app,
    required String title,
    required String text,
  }) {
    final join = '$title $text'.trim();
    final amount = _amount(join);
    if (amount == null || amount <= 0) return null;

    final direction = _direction(join.toLowerCase());
    final income = direction ?? false;

    return CandidateBank(
      app: app,
      amount: amount,
      type: income ? TransactionType.income : TransactionType.expense,
      counterparty: _counterparty(text, income),
      // Without a definite direction, transactions are still offered as expenses
      // (the most common case in bank notifications) but is marked as doubtful so
      // the user checks the type himself.
      doubtful: direction == null,
    );
  }

  /// `true` if money comes in, `false` if it goes out, `null` if it's uncertain.
  static bool? _direction(String small) {
    final outflow = _positionEarliest(small, _outflowWords);
    final inflow = _positionEarliest(small, _inflowWords);

    // The word that states the direction directly always wins. Position used
    // because BRI can include "out" and "in" in different sentences
    // ("Funds Rp. 750 out... KET.: in"), and the earlier one is
    // direction of the transaction.
    if (inflow != null && (outflow == null || inflow < outflow)) return true;
    if (outflow != null) return false;

    // There is only the word "top up": the direction must be read from the preposition.
    if (!_addBalanceWords.any(small.contains)) return null;

    final to = small.contains(' ke ');
    final from = small.contains(' dari ');
    // Without the preposition, or both ("top up from BCA to Jago"), nothing
    // basis for choosing a direction.
    if (to == from) return null;
    return from;
  }

  static int? _positionEarliest(String text, List<String> word) {
    int? earliest;
    for (final k in word) {
      final position = text.indexOf(k);
      if (position < 0) continue;
      if (earliest == null || position < earliest) earliest = position;
    }
    return earliest;
  }

  /// Rupiah does not use decimals: the part before the comma is taken and the period
  /// thousands were thrown away. `39.000` → 39000, `50.000,00` → 50000.
  ///
  /// The number preceded by the word "balance" is skipped, because it is not amount
  /// transaction.
  static int? _amount(String text) {
    for (final suitable in _amountPattern.allMatches(text)) {
      final start = suitable.start;
      final before = text
          .substring(start > 24 ? start - 24 : 0, start)
          .toLowerCase();
      if (_markerBalance.any(before.contains)) continue;

      final number = suitable.group(1)!.split(',').first.replaceAll('.', '');
      return int.tryParse(number);
    }
    return null;
  }

  /// The name of the transaction partner is used as an initial record.
  ///
  /// Taken from "to ..." (money out) or "from ..." (money in) to
  /// the first punctuation mark, because after that it is usually a bank help sentence
  /// ("Need help? Please Ask Jago on 1500 746."). What a name it turned out to be
  /// account number is blank.
  static String? _counterparty(String text, bool income) {
    final marker = income
        ? const [' dari ', ' ke ']
        : const [' ke ', ' kepada '];

    for (final p in marker) {
      final after = text.split(p);
      if (after.length < 2) continue;

      final name = after[1].split('.').first.split(',').first.trim();
      if (name.isEmpty) continue;
      if (_prefixNotCounterparty.any(name.toLowerCase().startsWith)) continue;
      if (_numberLength.hasMatch(name)) continue;
      return name.length > 80 ? name.substring(0, 80) : name;
    }
    return null;
  }

  /// A long series of numbers indicates the account number, not the name.
  static final RegExp _numberLength = RegExp(r'\d{6,}');
}
