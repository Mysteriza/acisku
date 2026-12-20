import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/services/voice/voice_transaction_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Voice input fills four columns at once without waiting for the fill order
/// manual (amount → wallet → category).
void main() {
  Wallet wallet(String id, String name) => Wallet(
    id: id,
    name: name,
    type: WalletType.cash,
    initialBalance: 0,
    icon: 'wallet',
    color: 0xFF1E6B4E,
    sortOrder: 0,
    archived: false,
    createdAt: 0,
    updatedAt: 0,
  );

  Category category(String id, String name, String type) => Category(
    id: id,
    name: name,
    type: type,
    icon: 'tag',
    color: 0xFF1E6B4E,
    sortOrder: 0,
    defaultValue: true,
    createdAt: 0,
    updatedAt: 0,
  );

  final listWallet = [
    wallet('w-tunai', 'Tunai'),
    wallet('w-jago', 'Bank Jago'),
  ];
  final listCategory = [
    category('k-makan', 'Makan & Minum', TransactionType.expense),
    category('k-gaji', 'Gaji', TransactionType.income),
  ];

  test('tanpa AI semua kolom tetap terisi dari ucapan', () {
    final results = parseSpeech(
      transcript: 'beli kopi 25000 tunai makan',
      typeStart: TransactionType.income,
      wallet: listWallet,
      category: listCategory,
    );

    expect(results.amount, 25000);
    expect(results.type, TransactionType.expense);
    expect(results.walletId, 'w-tunai');
    expect(results.categoryId, 'k-makan');
    // Used wallet names are removed from the record, and every word
    // capitalized because this is raw speech.
    expect(results.note, 'Kopi Makan');
  });

  test('kategori mengikuti jenis yang disebut, bukan jenis awal form', () {
    final results = parseSpeech(
      transcript: 'terima gaji lima juta',
      typeStart: TransactionType.expense,
      wallet: listWallet,
      category: listCategory,
    );

    expect(results.type, TransactionType.income);
    expect(results.categoryId, 'k-gaji');
    expect(results.amount, 5000000);
  });

  test('ucapan tanpa AI tetap mengisi semua kolom', () {
    final results = parseSpeech(
      transcript: 'jajan kopi 18rb pake bank jago',
      typeStart: TransactionType.expense,
      wallet: listWallet,
      category: listCategory,
    );

    expect(results.amount, 18000);
    expect(results.walletId, 'w-jago');
    // The word "coffee" designates the Eating & Drinking category without AI assistance.
    expect(results.categoryId, 'k-makan');
    expect(results.note, 'Kopi');
  });

  test('kata key khas mengisi kategori default_value', () {
    final results = parseSpeech(
      transcript: 'isi bensin 50rb pake tunai',
      typeStart: TransactionType.expense,
      wallet: listWallet,
      category: [
        ...listCategory,
        category('k-trans', 'Transportasi', TransactionType.expense),
      ],
    );

    expect(results.categoryId, 'k-trans');
    expect(results.amount, 50000);
  });

  test('dompet setelah kata dari/ke menang walau ada dua dompet', () {
    final results = parseSpeech(
      transcript: 'beli kopi 20rb dari tunai bukan bank jago',
      typeStart: TransactionType.expense,
      wallet: listWallet,
      category: listCategory,
    );

    expect(results.walletId, 'w-tunai');
  });

  group('kategori dipelajari dari riwayat note', () {
    final categoryHistory = [
      category('k-makan', 'Makan & Minum', TransactionType.expense),
      category('k-trans', 'Transportasi', TransactionType.expense),
    ];

    test('ucapan tanpa kata key tetap dapat kategori dari note', () {
      // "duct tape" is not in the keyword dictionary, but was recorded with
      // Eating & Drinking category — that's what's used.
      final results = parseSpeech(
        transcript: 'beli lakban 17000 pake tunai',
        typeStart: TransactionType.expense,
        wallet: listWallet,
        category: categoryHistory,
        categoryNote: {'lakban': 'k-makan'},
      );

      expect(results.note, 'Lakban');
      expect(results.categoryId, 'k-makan');
    });

    test('kata key default_value menang atas riwayat', () {
      final results = parseSpeech(
        transcript: 'isi bensin 50rb pake tunai',
        typeStart: TransactionType.expense,
        wallet: listWallet,
        category: categoryHistory,
        // History mistakenly remembers "petrol" as Eating & Drinking.
        categoryNote: {'bensin': 'k-makan'},
      );

      expect(results.categoryId, 'k-trans');
    });

    test('riwayat yang kategorinya sudah tidak ada diabaikan', () {
      final results = parseSpeech(
        transcript: 'beli lakban 17000 pake tunai',
        typeStart: TransactionType.expense,
        wallet: listWallet,
        category: categoryHistory,
        categoryNote: {'lakban': 'k-sudah-dihapus'},
      );

      expect(results.categoryId, isNull);
    });

    test('riwayat tidak dipakai untuk jenis transaksi lain', () {
      final results = parseSpeech(
        transcript: 'dapet lakban 17000 ke tunai',
        typeStart: TransactionType.income,
        wallet: listWallet,
        // The Eating & Drinking category exists for expenses only.
        category: categoryHistory,
        categoryNote: {'lakban': 'k-makan'},
      );

      expect(results.type, TransactionType.income);
      expect(results.categoryId, isNull);
    });
  });

  test('ucapan tanpa angka tidak menebak amount', () {
    final results = parseSpeech(
      transcript: 'jajan di kantin',
      typeStart: TransactionType.expense,
      wallet: listWallet,
      category: listCategory,
    );

    expect(results.amount, isNull);
    // The preposition "in" is removed, so the notes are just the name of the place.
    expect(results.note, 'Kantin');
  });

  test('note hanya berisi angka dikembalikan apa adanya', () {
    expect(tidyupNote('15000'), '15000');
    expect(tidyupNote('   '), isNull);
  });

  group('note dari ucapan', () {
    String? noteFrom(String speech, {List<String> saved = const []}) =>
        parseSpeech(
          transcript: speech,
          typeStart: TransactionType.expense,
          wallet: listWallet,
          category: listCategory,
          noteSaved: saved,
        ).note;

    test('salah ketik kecil memakai ejaan note lama', () {
      // Voice recognizers sometimes write "kwetiaw"; the old note "Kwetiau" is used
      // so that history is not split into two spellings for the same thing.
      expect(
        noteFrom('beli kwetiaw 17000 pake tunai', saved: ['Kwetiau']),
        'Kwetiau',
      );
      expect(
        noteFrom('beli ayam sabanaa 15000', saved: ['Ayam Sabana']),
        'Ayam Sabana',
      );
    });

    test('note yang benar-benar lain tidak dipaksa cocok', () {
      // “Coffee” and “Cooperative” are far apart; both notes are different and not
      // can overlap each other just because the letters are similar.
      expect(noteFrom('beli koperasi 50000', saved: ['Kopi']), 'Koperasi');
      expect(noteFrom('beli es 5000', saved: ['Teh']), 'Es');
    });

    test('contoh pemilik aplikasi menjadi note pendek', () {
      // "buy savanna chicken feed 15000 from jago bank" → "Savannah Chicken"
      expect(
        noteFrom('beli makan ayam sabana 15000 dari bank jago'),
        'Ayam Sabana',
      );
      expect(noteFrom('beli jajan cakwe 7000 pake bank jago'), 'Cakwe');
      expect(
        noteFrom('bayar langganan Spotify 25000 pake bank jago'),
        'Langganan Spotify',
      );
      expect(noteFrom('nerima uang dari ayah 1000000 ke bank jago'), 'Ayah');
      expect(noteFrom('dapet uang saku 250000 ke bank jago'), 'Saku');
    });

    test('note lama yang cocok dipakai ulang', () {
      expect(
        noteFrom(
          'beli makan ayam sabana 15000 dari bank jago',
          saved: ['Ayam Sabana', 'Kopi susu'],
        ),
        'Ayam Sabana',
      );
    });

    test('ejaan lama menang walau ucapan memakai huruf kecil', () {
      expect(
        noteFrom(
          'beli jajan cakwe 7000 pake bank jago',
          saved: ['Cakwe Medan'],
        ),
        'Cakwe Medan',
      );
    });

    test('note ejaan lama dipertahankan dari pilihan tersimpan', () {
      final results = parseSpeech(
        transcript: 'kopi susu 18rb pake bank jago',
        typeStart: TransactionType.expense,
        wallet: listWallet,
        category: listCategory,
        noteSaved: const ['Kopi Susu Gula Aren'],
      );

      expect(results.note, 'Kopi Susu Gula Aren');
    });

    test('name dompet di ucapan tidak masuk note', () {
      expect(tidyupNote('kopi jago', walletName: ['Bank Jago']), 'Kopi');
    });

    test('awalan Rp ikut terbuang, bukan jadi note', () {
      // Voice recognizers often write the amount as "Rp. 17,000"; the numbers
      // discarded for the amount column, don't leave "Rp" in the note.
      expect(
        noteFrom('beli makan ayam alibaba Rp17000 pakai tunai'),
        'Ayam Alibaba',
      );
      expect(noteFrom('bayar parkir Rp. 5000 pake tunai'), 'Parkir');
      expect(noteFrom('jajan kopi IDR 18000 pake bank jago'), 'Kopi');
      expect(tidyupNote('Rp 20000'), 'Rp 20000');
    });
  });

  group('ucapan transfer', () {
    final walletTransfer = [
      wallet('w-tunai', 'Tunai'),
      wallet('w-jago', 'Bank Jago'),
      wallet('w-bri', 'BRI'),
    ];

    ParseTransaction parse(String speech) => parseSpeech(
      transcript: speech,
      typeStart: TransactionType.expense,
      wallet: walletTransfer,
      category: listCategory,
    );

    test('empat variasi contoh pemilik aplikasi terbaca sebagai transfer', () {
      final example = {
        'transfer 50000 dari bank jago ke tunai': (
          from: 'w-jago',
          to: 'w-tunai',
          amount: 50000,
        ),
        'transfer 12000 dari tunai ke BRI': (
          from: 'w-tunai',
          to: 'w-bri',
          amount: 12000,
        ),
        '25000 ditransfer dari BRI ke bank jago': (
          from: 'w-bri',
          to: 'w-jago',
          amount: 25000,
        ),
        'dari bank jago ke tunai ditransfer 30000': (
          from: 'w-jago',
          to: 'w-tunai',
          amount: 30000,
        ),
      };

      for (final row in example.entries) {
        final results = parse(row.key);
        expect(results.transfer, isTrue, reason: row.key);
        expect(results.walletFromId, row.value.from, reason: row.key);
        expect(results.walletToId, row.value.to, reason: row.key);
        expect(results.amount, row.value.amount, reason: row.key);
        // The sentences are just commands, so there are no notes that need to be filled in.
        expect(results.note, isNull, reason: row.key);
        // Transfers have no category.
        expect(results.categoryId, isNull, reason: row.key);
      }
    });

    test('kata transfer menang atas kata kerja lain di kalimat', () {
      final results = parse('bayar 40000 transfer dari tunai ke BRI');

      expect(results.transfer, isTrue);
      expect(results.walletFromId, 'w-tunai');
      expect(results.walletToId, 'w-bri');
      expect(results.categoryId, isNull);
    });

    test('amount bersatuan singkat terbaca pada transfer', () {
      expect(parse('transfer 25rb dari tunai ke BRI').amount, 25000);
      expect(parse('transfer 1,5jt dari bank jago ke BRI').amount, 1500000);
    });

    test('transfer dengan keterangan tetap menyimpan catatannya', () {
      final results = parse('transfer 75000 dari bank jago ke tunai buat kos');

      expect(results.transfer, isTrue);
      expect(results.note, 'Kos');
    });

    test('ucapan tanpa kata transfer tetap pengeluaran', () {
      final results = parse('beli kopi 25000 pake tunai');

      expect(results.transfer, isFalse);
      expect(results.walletId, 'w-tunai');
    });
  });
}
