/// Changing Indonesian speech into nominal.
///
/// Used when the AI API key has not been set. When AI is available, extraction passes
/// the model is more accurate and this parser becomes a backup.
class TransactionParser {
  static const Map<String, int> _unit = {
    'nol': 0,
    'kosong': 0,
    'satu': 1,
    'dua': 2,
    'tiga': 3,
    'empat': 4,
    'lima': 5,
    'enam': 6,
    'tujuh': 7,
    'delapan': 8,
    'sembilan': 9,
    'sepuluh': 10,
    'sebelas': 11,
  };

  static const Map<String, int> _scale = {
    'ribu': 1000,
    'seribu': 1000,
    'juta': 1000000,
    'sejuta': 1000000,
    'miliar': 1000000000,
    'milyar': 1000000000,
  };

  /// A nominal limit that is still reasonable for one transaction.
  ///
  /// Speech text comes from outside and can contain very long strings of digits
  /// or repeated scales. Without limit, the result becomes `Infinity`
  /// and `round()` throws an error instead of returning `null`.
  static const double _limitNominal = 1e15;

  /// Returns the nominal value, or `null` if no number is recognized.
  static int? nominal(String text) {
    final angkaDigit = _fromDigit(text);
    if (angkaDigit != null) return angkaDigit;
    return _fromKata(text);
  }

  /// Reading nominals called words.
  ///
  /// Voice recognition does not always say numbers in a standard way. Three habits
  /// should still read correctly:
  /// - **Digits are called one by one.** "twenty thousand five one" is
  ///   20,051, not 20,006; a series of units not followed by a multiplier is read
  ///   as digits, not added up.
  /// - **"zero" as a denominator for empty places.** "twenty thousand zero five one"
  ///   also 20,051 — that zero marks the empty hundreds/tens.
  /// - **Fractions on a scale.** "one and a half million" and "two point five million"
  ///   both 2,500,000/1,500,000, because people call the value of millions as
  ///   fraction, not as "two million five hundred thousand".
  ///
  /// Rupiah is not decimal, so fractions that do not follow a scale are discarded:
  /// "twenty thousand point five" is still 20,000, not 20,005.
  static int? _fromKata(String text) {
    final kata = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((k) => k.isNotEmpty)
        .toList();
    if (kata.isEmpty) return null;

    final run = <int>[];
    final fraction = <int>[];
    var total = 0.0;
    var group = 0.0;
    var half = false;
    var modeFraction = false;
    var availableAngka = false;

    /// Series of digits as one number: `[0, 5, 1]` becomes 51.
    double valueRun() {
      var nilai = 0;
      for (final d in run) {
        nilai = nilai * 10 + d;
      }
      return nilai.toDouble();
    }

    /// The multiplier uses the entire series of digits in front of it: "five one thousand"
    /// means 51 thousand, not 5 thousand then 1 thousand.
    double fetchRun() {
      final nilai = valueRun();
      run.clear();
      return nilai;
    }

    double valueFraction() {
      var nilai = 0.0;
      var share = 1.0;
      for (final d in fraction) {
        nilai = nilai * 10 + d;
        share *= 10;
      }
      return nilai / share;
    }

    void cleanitFraction() {
      fraction.clear();
      modeFraction = false;
    }

    for (final k in kata) {
      final angka = _unit[k];
      if (angka != null) {
        if (angka >= 10) {
          // "ten" and "eleven" are already whole values, not digits.
          group += angka;
          run.clear();
        } else if (modeFraction) {
          fraction.add(angka);
        } else {
          run.add(angka);
        }
        availableAngka = true;
        continue;
      }

      if (k == 'koma' || k == 'desimal') {
        modeFraction = true;
        continue;
      }

      if (k == 'setengah') {
        half = true;
        availableAngka = true;
        continue;
      }

      switch (k) {
        case 'seratus':
          group += 100;
          run.clear();
          availableAngka = true;
        case 'ratus':
        case 'ratusan':
          group += (run.isEmpty ? 1 : fetchRun()) * 100;
          availableAngka = true;
        case 'puluh':
          group += (run.isEmpty ? 1 : fetchRun()) * 10;
          availableAngka = true;
        case 'belas':
          group += 10 + (run.isEmpty ? 0 : fetchRun());
          availableAngka = true;
        default:
          final scale = _scale[k];
          if (scale == null) continue;
          final basic =
              group +
              (run.isEmpty ? 0 : valueRun()) +
              valueFraction() +
              (half ? 0.5 : 0);
          // A scale without a number in front of it is only natural as the first word
          // ("thousand" = one thousand) or the full form "one thousand"/"a million". Apart from that
          // means the scale is repeated, e.g. "billion billion"; it's garbled speech and
          // it is better not to guess than to produce a false nominal.
          final independent = k == 'seribu' || k == 'sejuta';
          if (basic == 0 && total > 0 && !independent) return null;
          total += (basic == 0 ? 1 : basic) * scale;
          group = 0;
          run.clear();
          cleanitFraction();
          half = false;
          availableAngka = true;
      }
    }

    total += group + (run.isEmpty ? 0 : valueRun());
    final nilai = total.round();
    if (!availableAngka || !total.isFinite || total > _limitNominal) {
      return null;
    }
    if (nilai <= 0) return null;
    return nilai;
  }

  /// Numbers written with digits, for example "25000" or "25,000".
  ///
  /// Numbers that use units indicate a combined amount, so add them up:
  /// "20 thousand 500" is 20,500. No units, the largest is used
  /// so that "buy 2 coffees 25000" does not become 2, and a small number is called
  /// before the nominal value is not included ("buy 2 coffees for 20 thousand" is still 20,000).
  static int? _fromDigit(String text) {
    // Numbers may be followed by short units: "25 thousand", "25 thousand", "1.5 million".
    // Units must end at word boundaries: without `\b`, "2 copies" is read as
    // "2k" and the nominal value is also multiplied by a thousand.
    final pola = RegExp(
      r'(\d[\d.,]*)\s*(?:(ribu|rb|juta|jt|miliar|milyar|k)\b)?',
      caseSensitive: false,
    );

    var amount = 0.0;
    var availableUnit = false;
    int? biggest;
    for (final m in pola.allMatches(text)) {
      final angka = _valueAngka(m.group(1)!);
      if (angka == null || !angka.isFinite) continue;
      final factor = _factorUnit(m.group(2));
      final nilai = angka * factor;
      if (!nilai.isFinite || nilai <= 0 || nilai > _limitNominal) continue;

      if (factor > 1) {
        availableUnit = true;
        amount += nilai;
      } else if (availableUnit) {
        // The smaller part after the main nominal is also attached.
        amount += nilai;
      }
      if (biggest == null || nilai > biggest) biggest = nilai.round();
    }

    if (biggest == null) return null;
    final results = availableUnit ? amount : biggest.toDouble();
    if (!results.isFinite || results > _limitNominal || results <= 0) {
      return null;
    }
    return results.round();
  }

  /// The numeric value of numeric chunks, including thousands and decimal points.
  static double? _valueAngka(String text) {
    final clean = text.trim().replaceAll(RegExp(r'[.,]$'), '');
    if (clean.isEmpty) return null;

    // "1,250,000" and "1,250,000" = thousands separator, not decimal.
    if (RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(clean)) {
      return double.tryParse(clean.replaceAll(RegExp(r'[.,]'), ''));
    }
    // "1.5" and "2.5" = fractions (used with units: 1.5 million).
    final fraction = RegExp(r'^(\d+)[.,](\d{1,2})$').firstMatch(clean);
    if (fraction != null) {
      return double.tryParse('${fraction.group(1)}.${fraction.group(2)}');
    }
    return double.tryParse(clean.replaceAll(RegExp(r'[.,]'), ''));
  }

  /// The multiplier for the unit is named after the number.
  static double _factorUnit(String? unit) {
    return switch (unit?.toLowerCase()) {
      'ribu' || 'rb' || 'k' => 1000,
      'juta' || 'jt' => 1000000,
      'miliar' || 'milyar' => 1000000000,
      _ => 1,
    };
  }

  /// The name of the wallet or category mentioned in the greeting.
  static String? suitableName(String text, Iterable<String> candidate) {
    final lettersSmall = text.toLowerCase();
    for (final nama in candidate) {
      if (lettersSmall.contains(nama.toLowerCase())) return nama;
    }
    // The voice recognizer sometimes combines the words: "bankjago". Compared again
    // without a space before giving up.
    final meeting = lettersSmall.replaceAll(RegExp(r'\s+'), '');
    for (final nama in candidate) {
      final nameMeeting = nama.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      if (nameMeeting.isNotEmpty && meeting.contains(nameMeeting)) return nama;
    }
    return null;
  }

  /// Text without spaces along with an index map to the original text.
  ///
  /// Used to match the name which is pronounced fused ("bankjago") however
  /// still know its position in the original sentence, so that the words `dari`/`ke` before
  /// the name can still be read.
  static ({String text, List<int> map}) _closeit(String text) {
    final buf = StringBuffer();
    final map = <int>[];
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c.trim().isEmpty) continue;
      buf.write(c.toLowerCase());
      map.add(i);
    }
    return (text: buf.toString(), map: map);
  }

  /// `true` if the statement contains the word "transfer".
  ///
  /// This word determines the type: as it appears — including the form
  /// "transferred" — the word is transfer between wallets, not expenditure
  /// or income, whatever the other verbs in the sentence.
  static bool transfer(String text) => RegExp(
    r'\b(transfer|ditransfer|mentransfer|transfernya)\b',
    caseSensitive: false,
  ).hasMatch(text);

  /// The wallet that is mentioned right after the words `dari` or `ke`, or `null`.
  ///
  /// Used ordinary sayings: "buy coffee with a master" has no connection,
  /// while "buy coffee from cash" refers to cash even though the sentence is the same
  /// mentioned another wallet.
  static String? walletAfterLiaison(String text, Iterable<String> candidate) {
    for (final s in _designationWallet(text, candidate)) {
      if (s.liaison != null) return s.nama;
    }
    return null;
  }

  /// Wallet pair on transfer greeting.
  ///
  /// The order of designations is not determinative; what is read is the exact conjunction
  /// before the wallet name. So "from jago bank to cash transferred 30000" and
  /// "25000 transferred from BRI to bank jago" both read.
  static ({String? from, String? to}) walletTransfer(
    String text,
    Iterable<String> candidate,
  ) {
    final designation = _designationWallet(text, candidate);
    if (designation.isEmpty) return (from: null, to: null);

    String? from;
    String? to;
    for (final s in designation) {
      if (s.liaison == 'dari' && from == null) from = s.nama;
      if (s.liaison == 'ke' && to == null) to = s.nama;
    }

    // Without a clear conjunction, the order of designation is used: wallet first
    // considered the origin, the second wallet the destination.
    if (from == null && to == null) {
      from = designation.first.nama;
      if (designation.length > 1) to = designation[1].nama;
    }
    return (from: from, to: to);
  }

  /// All wallet names that appear, in order, along with their closest link.
  static List<({String nama, String? liaison})> _designationWallet(
    String text,
    Iterable<String> candidate,
  ) {
    final lettersSmall = text.toLowerCase();
    final findings = <({int start, int end, String nama})>[];

    for (final nama in candidate) {
      final clean = nama.trim().toLowerCase();
      if (clean.isEmpty) continue;
      for (final m in RegExp(RegExp.escape(clean)).allMatches(lettersSmall)) {
        findings.add((start: m.start, end: m.end, nama: nama));
      }
    }
    if (findings.isEmpty) return const [];

    // The name spoken together ("bankjago") is searched in text without spaces.
    final meeting = _closeit(lettersSmall);
    for (final nama in candidate) {
      final nameMeeting = nama.trim().toLowerCase().replaceAll(
        RegExp(r'\s+'),
        '',
      );
      if (nameMeeting.isEmpty) continue;
      for (final m in RegExp(
        RegExp.escape(nameMeeting),
      ).allMatches(meeting.text)) {
        final start = meeting.map[m.start];
        final end = meeting.map[m.end - 1] + 1;
        final alreadyAvailable = findings.any(
          (t) => start < t.end && t.start < end,
        );
        if (!alreadyAvailable) {
          findings.add((start: start, end: end, nama: nama));
        }
      }
    }
    if (findings.isEmpty) return const [];

    // The longest name wins if it stacks up ("Bank Jago" vs "Jago").
    findings.sort((a, b) {
      final different = a.start.compareTo(b.start);
      return different != 0
          ? different
          : (b.end - b.start).compareTo(a.end - a.start);
    });
    final used = <({int start, int end, String nama})>[];
    for (final t in findings) {
      final overlaps = used.any((d) => t.start < d.end && d.start < t.end);
      if (!overlaps) used.add(t);
    }

    final results = <({String nama, String? liaison})>[];
    var limit = 0;
    for (final t in used) {
      results.add((
        nama: t.nama,
        liaison: _liaisonLast(lettersSmall.substring(limit, t.start)),
      ));
      limit = t.end;
    }
    return results;
  }

  /// The last conjunction (`dari`/`ke`) in [text].
  static String? _liaisonLast(String text) {
    String? results;
    for (final m in RegExp(r'\b(dari|ke)\b').allMatches(text)) {
      results = m.group(1);
    }
    return results;
  }

  /// A word that indicates outgoing money.
  static const List<String> _kataOutflow = [
    'beli',
    'bayar',
    'jajan',
    'belanja',
    'isi',
    'keluar',
    'keluarganya',
    'habis',
    'tagihan',
  ];

  /// A word that indicates incoming money.
  static const List<String> _kataInflow = [
    'terima',
    'nerima',
    'menerima',
    'dapat',
    'dapet',
    'gaji',
    'bonus',
    'masuk',
    'dikasih',
    'diberi',
    'untung',
    'cair',
  ];

  /// Guessing the type of transaction from speech.
  ///
  /// Determine the list of categories to search for before matching, and use
  /// completely local — voice input doesn't call the AI. `null` means no
  /// there is a recognized marker word.
  static String? tipe(String text) {
    final kata = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .toSet();

    for (final k in _kataInflow) {
      if (kata.contains(k)) return 'pemasukan';
    }
    for (final k in _kataOutflow) {
      if (kata.contains(k)) return 'pengeluaran';
    }
    return null;
  }
}
