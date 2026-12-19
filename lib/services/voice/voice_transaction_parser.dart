import 'package:flutter/foundation.dart' hide Category;

import '../../core/db/app_database.dart';
import 'transaction_parser.dart';

/// The result of one utterance that has been translated into a choice of form.
@immutable
class ParseTransaction {
  const ParseTransaction({
    required this.tipe,
    this.transfer = false,
    this.nominal,
    this.walletId,
    this.walletFromId,
    this.walletToId,
    this.categoryId,
    this.catatan,
  });

  /// `pemasukan` or `pengeluaran`. Ignore if [transfer] evaluates to true,
  /// because wallet transfers do not have an in/out type.
  final String tipe;

  /// `true` if the statement contains the word "transfer" → move funds between wallets.
  final bool transfer;

  /// `null` means the speech does not mention numbers that can be read.
  final int? nominal;
  final String? walletId;

  /// Origin and destination wallets for transfer greetings.
  final String? walletFromId;
  final String? walletToId;

  final String? categoryId;
  final String? catatan;
}

/// Keywords that indicate a specific default category.
///
/// Used only if the category with that name still exists in the user list,
/// so deleted or renamed categories never reappear from
/// here. All recognition runs locally — voice input doesn't call the AI.
const Map<String, List<String>> _kataKeyCategory = {
  'Makan & Minum': [
    'makan',
    'minum',
    'jajan',
    'kopi',
    'teh',
    'boba',
    'nasi',
    'ayam',
    'bakso',
    'mie',
    'sate',
    'martabak',
    'cakwe',
    'sarapan',
    'siang',
    'malam',
    'warung',
    'kantin',
    'resto',
    'restoran',
    'cafe',
    'kafe',
    'sabana',
    'gofood',
    'grabfood',
    // Culinary items that are often mentioned but are not on the initial list.
    'kwetiau',
    'kwetiaw',
    'bakmi',
    'soto',
    'rawon',
    'gado',
    'seblak',
    'dimsum',
    'siomay',
    'batagor',
    'pempek',
    'bubur',
    'roti',
    'susu',
    'gorengan',
    'warteg',
    'padang',
    'hokben',
    'kfc',
    'mcd',
    'burger',
    'pizza',
    'sushi',
    'donat',
    'kue',
    'catering',
    'prasmanan',
    'bekal',
    'cilok',
    'cimol',
  ],
  'Transportasi': [
    'bensin',
    'pertalite',
    'pertamax',
    'ojek',
    'gojek',
    'grab',
    'taksi',
    'angkot',
    'bus',
    'kereta',
    'parkir',
    'tol',
    'bengkel',
    'servis',
    'tiket',
    // Fuel, online transportation and other public transportation.
    'bbm',
    'solar',
    'dexlite',
    'spbu',
    'shell',
    'ojol',
    'maxim',
    'indriver',
    'krl',
    'mrt',
    'lrt',
    'transjakarta',
    'angkutan',
    'grabcar',
    'gocar',
    'travel',
    'oli',
    'stnk',
    'etoll',
    'flazz',
  ],
  'Belanja': [
    'belanja',
    'indomaret',
    'alfamart',
    'superindo',
    'toko',
    'mall',
    'shopee',
    'tokopedia',
    'lazada',
    'baju',
    'sepatu',
    'celana',
    // Daily shopping and frequently mentioned shops.
    'sayur',
    'buah',
    'pasar',
    'grocery',
    'hypermart',
    'lottemart',
    'transmart',
    'elektronik',
    'gadget',
    'aksesoris',
    'kosmetik',
    'skincare',
    'laundry',
  ],
  'Tagihan': [
    'listrik',
    'air',
    'wifi',
    'internet',
    'pulsa',
    'kuota',
    'bpjs',
    'kos',
    'sewa',
    'cicilan',
    'tagihan',
    'pln',
    'pdam',
    'telkom',
    // Subscriptions, fees and regular deposits.
    'gas',
    'elpiji',
    'indihome',
    'biznet',
    'iuran',
    'asuransi',
    'donasi',
    'zakat',
    'infaq',
    'sedekah',
    'tvkabel',
  ],
  'Kesehatan': [
    'obat',
    'dokter',
    'apotek',
    'rumahsakit',
    'klinik',
    'vitamin',
    'masker',
    'periksa',
    // Visits and drug purchases.
    'vaksin',
    'gigi',
    'dentist',
    'lab',
    'fisioterapi',
  ],
  'Hiburan': [
    'nonton',
    'bioskop',
    'netflix',
    'spotify',
    'game',
    'konser',
    'liburan',
    'youtube',
    'steam',
    'karaoke',
    'wisata',
    'hotel',
    'pesawat',
  ],
  'Pendidikan': [
    'buku',
    'sekolah',
    'kuliah',
    'kursus',
    'spp',
    'seminar',
    'les',
    'udemy',
    'coursera',
    'pelatihan',
    'modul',
    'atk',
  ],
  'Rumah': [
    'rumah',
    'perabot',
    'kasur',
    'lampu',
    'sabun',
    'deterjen',
    'galon',
    'kontrakan',
    'renovasi',
    'furnitur',
    'meja',
    'kursi',
    'prabot',
    'kebersihan',
    'sapu',
  ],
  'Gaji': ['gaji', 'upah', 'honor', 'payroll', 'gajian', 'lembur', 'tunjangan'],
  'Bonus': ['bonus', 'insentif', 'komisi', 'thr', 'reward', 'cashback'],
  'Investasi': [
    'investasi',
    'dividen',
    'bunga',
    'saham',
    'reksadana',
    'crypto',
    'obligasi',
    'deposito',
    'emas',
    'bibit',
  ],
  'Hadiah': ['hadiah', 'kado', 'angpao', 'angpau', 'hampers', 'souvenir'],
};

/// Translate a single utterance into a form entry, completely locally.
///
/// Each section is scored individually: amount, wallet, category, and note
/// don't wait for each other. The words "25 thousand coffee snacks using cash" must be filled in
/// all four even though the user has not touched a single column — the order of filling
/// manual (amount → wallet → category) does not apply in voice lines.
ParseTransaction parseSpeech({
  required String transcript,
  required String typeStart,
  List<Wallet> wallet = const [],
  List<Category> category = const [],
  List<String> noteSaved = const [],
  Map<String, String> categoryNote = const {},
}) {
  final text = transcript.trim();
  final nameWallet = [for (final d in wallet) d.nama];

  // The word "transfer" determines its own type: as long as the sentence moves
  // funds, no category selected.
  if (TransactionParser.transfer(text)) {
    final fromTo = TransactionParser.walletTransfer(text, nameWallet);
    return ParseTransaction(
      tipe: typeStart,
      transfer: true,
      nominal: TransactionParser.nominal(text),
      walletFromId: _idWallet(wallet, fromTo.from),
      walletToId: _idWallet(wallet, fromTo.to),
      catatan: _noteTransfer(text, nameWallet, noteSaved),
    );
  }

  final tipe = TransactionParser.tipe(text) ?? typeStart;
  final categoryInline = [
    for (final k in category)
      if (k.tipe == tipe) k,
  ];

  final nameWalletUsed = _walletFromSpeech(text, nameWallet);
  final nameCategory = _categoryFromSpeech(text, categoryInline);

  // Notes are tidied up first: wallet and numbers are used at the top,
  // so all that remains is the gist of the notes.
  final catatan = selectNote(
    tidyupNote(text, nameWallet: nameWallet, capitalEachKata: true),
    noteSaved,
  );

  return ParseTransaction(
    tipe: tipe,
    nominal: TransactionParser.nominal(text),
    walletId: _idWallet(wallet, nameWalletUsed),
    // Category names and keywords are more powerful than history; history of use
    // when neither finds anything, e.g. saying "kwetiau 17000".
    categoryId:
        _idWalletCategory(categoryInline, nameCategory) ??
        _categoryFromHistory(catatan, categoryInline, categoryNote),
    catatan: catatan,
  );
}

/// Categories that have been used for the same record.
///
/// The result is only used if the category still exists **and** the type matches
/// with this transaction, there will be no categories that are deleted or changed types
/// never reappeared from here.
String? _categoryFromHistory(
  String? catatan,
  List<Category> candidate,
  Map<String, String> categoryNote,
) {
  if (catatan == null) return null;
  final id = categoryNote[catatan.toLowerCase()];
  if (id == null) return null;
  return candidate.any((k) => k.id == id) ? id : null;
}

/// Wallet ID of the matching name.
String? _idWallet(List<Wallet> wallet, String? nama) {
  if (nama == null) return null;
  return wallet.where((d) => d.nama == nama).map((d) => d.id).firstOrNull;
}

/// The category id of the matched name.
String? _idWalletCategory(List<Category> category, String? nama) {
  if (nama == null) return null;
  return category.where((k) => k.nama == nama).map((k) => k.id).firstOrNull;
}

/// The wallet mentioned in the speech.
///
/// Connecting words first: "buy coffee with a champ" fills the wallet from the name
/// intact, while "from cash" / "to bri" uses the wallet right after
/// connector even though the sentence mentions more than one wallet.
String? _walletFromSpeech(String text, List<String> candidate) {
  final connected = TransactionParser.walletAfterLiaison(text, candidate);
  if (connected != null) return connected;

  // Speech without linking: full name, then the important words of the name.
  return _matchFree(text, candidate);
}

/// The most likely category of speech.
///
/// The order: the name of the category mentioned in its entirety, then keywords specific to the category
/// default ("coffee" → Eating & Drinking), then important words from the category name.
String? _categoryFromSpeech(String text, List<Category> candidate) {
  final nama = [for (final k in candidate) k.nama];
  final intact = TransactionParser.suitableName(text, nama);
  if (intact != null) return intact;

  final kata = _kataSpeech(text);
  String? best;
  var longest = 0;
  for (final k in candidate) {
    for (final kunci in _kataKeyCategory[k.nama] ?? const <String>[]) {
      if (!kata.contains(kunci)) continue;
      if (kunci.length > longest) {
        best = k.nama;
        longest = kunci.length;
      }
    }
  }
  if (best != null) return best;

  return _matchFree(text, nama);
}

/// Speech words without punctuation, ready to be matched exactly.
Set<String> _kataSpeech(String text) => text
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((k) => k.isNotEmpty)
    .toSet();

/// Matching greetings with a single name without AI.
///
/// Two levels: the full name in speech, then the important words of the name. Just
/// words of four letters or more used at the second level, so that
/// Short words do not drag the wallet or other categories.
String? _matchFree(String text, List<String> candidate) {
  final nameIntact = TransactionParser.suitableName(text, candidate);
  if (nameIntact != null) return nameIntact;

  final kata = _kataSpeech(text).where((k) => k.length >= 4).toSet();
  if (kata.isEmpty) return null;

  String? best;
  var longest = 0;
  for (final nama in candidate) {
    for (final part in nama.toLowerCase().split(RegExp(r'[^a-z]+'))) {
      if (part.length < 4 || !kata.contains(part)) continue;
      if (part.length > longest) {
        best = nama;
        longest = part.length;
      }
    }
  }
  return best;
}

/// Notes for transfer remarks.
///
/// "transfer 50000 from jago bank to cash" has no records: all over
/// the sentence is just a command. [tidyNote] returns the original text if
/// there is no remainder that can be used, so the remainder is still called "transfer"
/// discarded rather than repeated as a note.
String? _noteTransfer(
  String text,
  List<String> nameWallet,
  List<String> saved,
) {
  final neat = tidyupNote(text, nameWallet: nameWallet, capitalEachKata: true);
  if (neat == null) return null;
  if (TransactionParser.transfer(neat)) return null;
  return selectNote(neat, saved);
}

/// Remove numbers, verbs, and wallet names from speech for notes
/// nice to read.
///
/// "buy savanna chicken feed 15000 from jago bank" → "savanna chicken". The wallet
/// mentioned in the greeting is already used in the wallet column, so repeating it in
/// notes are just noise.
///
/// Text that is entirely numbers/verbs is returned as is: notes
/// a blank is worse than a slightly redundant note.
String? tidyupNote(
  String? text, {
  List<String> nameWallet = const [],
  bool capitalEachKata = false,
}) {
  if (text == null || text.trim().isEmpty) return null;

  // Numbers are discarded along with their units: "18k" is completely gone, not left over
  // The "rb" then reads as a note.
  var results = text.replaceAll(
    RegExp(
      r'\d[\d.,]*\s*(ribu|rb|juta|jt|miliar|milyar|k)?\b',
      caseSensitive: false,
    ),
    ' ',
  );

  // "Rp" / "Rp." / "IDR" sticks to the discarded number above, so
  // the rest has to go with it — otherwise, the note just says "Rp."
  results = results.replaceAll(
    RegExp(r'\b(?:rp|idr)\.?\s*', caseSensitive: false),
    ' ',
  );

  // The name of the wallet is discarded first, including the long form ("Bank Jago"
  // also delete the words "bank" and "jago").
  for (final nama in nameWallet) {
    if (nama.trim().isEmpty) continue;
    results = results.replaceAll(
      RegExp(RegExp.escape(nama), caseSensitive: false),
      ' ',
    );
    for (final part in nama.split(RegExp(r'\s+'))) {
      if (part.length < 4) continue;
      results = results.replaceAll(
        RegExp('\\b${RegExp.escape(part)}\\b', caseSensitive: false),
        ' ',
      );
    }
  }

  results = results
      .replaceAll(RegExp(r'\b\d+\b'), ' ')
      .replaceAll(
        RegExp(
          r'\b(beli|bayar|bayarin|jajan|catat|catet|terima|nerima|dapet|dapat|'
          r'pakai|pake|dengan|dari|ke|di|buat|untuk|isi|transfer|ditransfer|'
          r'mentransfer|kirim|sebesar|seharga|uang|duit|rupiah|'
          r'tolong|mohon|dong|sih|nih|deh|ya|kak|bang|min)\b',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  // The verb eat/drink is only discarded if there are other words
  // remaining: “eat savanna chickens” → “savanna chickens”, but “lunch” remains
  // intact and not become "daytime".
  final kata = results.isEmpty ? <String>[] : results.split(' ');
  if (kata.length > 1 &&
      const {
        'makan',
        'minum',
        'sarapan',
        'jajan',
      }.contains(kata.first.toLowerCase())) {
    kata.removeAt(0);
    results = kata.join(' ').trim();
  }

  if (results.isEmpty) return text.trim();
  if (!capitalEachKata) {
    return results[0].toUpperCase() + results.substring(1);
  }
  return _capitalization(results);
}

/// Use notes that have already been used if the content is the same.
///
/// Newly typed "savannah chickens" from the sound will use the old notes
/// "Savannah Chicken" — so history isn't split into two spellings for
/// the same transaction.
///
/// Multilevel matching, from most certain:
/// 1. exactly the same (no difference in upper/lower case),
/// 2. one loads the other,
/// 3. **similar** — just a few letters different, to catch typos
///    voice recognition ("kwetiaw" for "Kwetiau").
///
/// Step 3 is intentionally conservative: one letter difference per five letters, at most
/// three, and their lengths should not differ much. Without that limit, that note
/// completely else can be mixed up — and a wrong note is worse than that
/// New notes that have never been used.
String? selectNote(String? candidate, List<String> saved) {
  if (candidate == null || candidate.trim().isEmpty) return null;
  final search = candidate.toLowerCase().trim();

  for (final t in saved) {
    if (t.toLowerCase().trim() == search) return t;
  }

  // One record contains another, e.g. saying "savannah chicken" versus notes
  // old "Savannah Chicken is delicious". The longest one wins so they don't choose
  // too short cut.
  String? best;
  var length = 0;
  for (final t in saved) {
    final n = t.toLowerCase().trim();
    if (n.length < 3) continue;
    if (!(n.contains(search) || search.contains(n))) continue;
    if (n.length > length) {
      best = t;
      length = n.length;
    }
  }
  if (best != null) return best;

  return _noteSimilar(search, saved) ?? candidate.trim();
}

/// Saved records that are most similar to [search], or `null`.
String? _noteSimilar(String search, List<String> saved) {
  final limit = limitDifferentLetters(search.length);
  if (limit == 0) return null;

  String? best;
  var distanceBest = limit + 1;
  for (final t in saved) {
    final n = t.toLowerCase().trim();
    if (n.isEmpty) continue;

    // Lengths that are too different are not typos, but rather notes
    // other. The two-letter spacing on “coffee” versus “cooperative” doesn't make sense.
    final lengthAcuan = search.length > n.length ? search.length : n.length;
    if (n.length < search.length * 0.6 || search.length < n.length * 0.6) {
      continue;
    }
    if (lengthAcuan > 3 && (search.length - n.length).abs() > limit) continue;

    final distance = _distanceLetters(search, n);
    if (distance <= limit && distance < distanceBest) {
      distanceBest = distance;
      best = t;
    }
  }
  return best;
}

/// How many different letters are still considered typos for length [length].
///
/// One difference per five letters, maximum three, and no tolerance for text
/// a very short one: “ice” and “tea” are only two letters apart but they are both
/// different notes.
int limitDifferentLetters(int length) {
  if (length < 5) return 0;
  if (length < 10) return 1;
  if (length < 15) return 2;
  return 3;
}

/// Levenshtein distance of two short texts (number of letters that need to be replaced,
/// inserted, or removed).
int _distanceLetters(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var previous = List<int>.generate(b.length + 1, (i) => i);
  var now = List<int>.filled(b.length + 1, 0);

  for (var i = 1; i <= a.length; i++) {
    now[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final delete = previous[j] + 1;
      final insert = now[j - 1] + 1;
      final replace = previous[j - 1] + cost;
      now[j] = delete < insert
          ? (delete < replace ? delete : replace)
          : (insert < replace ? insert : replace);
    }
    final exchange = previous;
    previous = now;
    now = exchange;
  }
  return previous[b.length];
}

/// Capital letters at the beginning of each word, without destroying the correct spelling.
///
/// “spotify” → “Spotify”; "GoPay" and "BANK BCA" are left as is.
String _capitalization(String text) {
  return text
      .split(' ')
      .map((kata) {
        if (kata.isEmpty) return kata;
        final availableCapital = kata.substring(1).contains(RegExp('[A-Z]'));
        final allCapital = kata == kata.toUpperCase();
        if (availableCapital || allCapital) return kata;
        return kata[0].toUpperCase() + kata.substring(1);
      })
      .join(' ');
}
