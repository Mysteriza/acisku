import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:acisku/services/voice/speech_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Pilihan sumber dana ditandai centang di barisnya sendiri, bukan properti
/// `selected` milik chip.
bool sumberTerpilih(WidgetTester tester, String nama) {
  final baris = find
      .ancestor(of: find.text(nama), matching: find.byType(InkWell))
      .first;
  return tester
      .widgetList(
        find.descendant(of: baris, matching: find.byIcon(Icons.check)),
      )
      .isNotEmpty;
}

/// Mesin suara palsu: meniru hasil rekaman tanpa mikrofon.
class _MesinPalsu implements MesinSuara {
  void Function()? _selesai;
  void Function(String)? _galat;
  void Function(String)? _hasil;

  int kaliMulai = 0;
  int kaliSiapkan = 0;

  /// Putaran pertama gagal siap; putaran kedua berhasil.
  bool gagalSiapPertama = false;

  @override
  Future<bool> siapkan({
    required void Function() saatSelesai,
    void Function(String pesan)? saatGalat,
  }) async {
    kaliSiapkan++;
    _selesai = saatSelesai;
    _galat = saatGalat;
    if (gagalSiapPertama && kaliSiapkan == 1) return false;
    return true;
  }

  @override
  Future<void> mulai(void Function(String) onHasil) async {
    kaliMulai++;
    _hasil = onHasil;
  }

  @override
  Future<void> berhenti() async {}

  @override
  Future<void> batalkan() async {}

  /// Hasil pengenalan, lalu sesi selesai seperti mesin sungguhan.
  void ucap(String teks) {
    _hasil?.call(teks);
    _selesai?.call();
  }

  /// Sesi berakhir tanpa hasil.
  void selesai() => _selesai?.call();

  void galat(String pesan) => _galat?.call(pesan);
}

void main() {
  late AppDatabase db;
  late _MesinPalsu mesin;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    db = AppDatabase.memori();
    mesin = _MesinPalsu();
    final dompet = WalletRepository(db);
    await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    await dompet.simpan(
      nama: 'Bank Jago',
      tipe: TipeDompet.bank,
      saldoAwal: 500000,
      ikon: 'account_balance',
      warna: 0xFF17513C,
    );
    final kategori = CategoryRepository(db);
    await kategori.simpan(
      nama: 'Makan & Minum',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );
    await kategori.simpan(
      nama: 'Transportasi',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  /// Memasang halaman uji.
  Future<void> pasang(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(home: AddTransactionPage(mesinSuara: mesin)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Melepas pohon widget di dalam zona tes, supaya penutupan stream drift
  /// tidak meninggalkan timer yang menggantung saat tes selesai.
  Future<void> lepas(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  Future<void> bukaLembar(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.mic_none));
    await tester.pumpAndSettle();
  }

  /// Mengucapkan sesuatu lalu menunggu formulir benar-benar terisi.
  ///
  /// Lembar ditutup lebih dulu, dan setelah itu formulir menunggu daftar dompet
  /// serta kategori dari database. Satu `pumpAndSettle` saja belum cukup.
  Future<void> ucapkan(WidgetTester tester, String teks) async {
    mesin.ucap(teks);
    for (var i = 0; i < 5; i++) {
      await tester.pumpAndSettle();
    }
  }

  testWidgets('tombol mic menyiapkan ulang saat mesin belum siap', (
    tester,
  ) async {
    mesin.gagalSiapPertama = true;
    await pasang(tester);
    await bukaLembar(tester);

    // Putaran pertama gagal: tombol tidak merekam, tetapi alasannya terlihat.
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(
      find.textContaining('Pengenalan suara HP tidak aktif'),
      findsOneWidget,
    );

    // Ketukan berikutnya menyiapkan ulang lalu mulai merekam.
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();

    expect(mesin.kaliSiapkan, 2);
    expect(mesin.kaliMulai, 1);
    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('mikrofon menyala sendiri dan ucapan mengisi formulir', (
    tester,
  ) async {
    await pasang(tester);
    await bukaLembar(tester);

    // Lembar terbuka sudah dalam keadaan merekam.
    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
    expect(mesin.kaliMulai, 1);

    await ucapkan(tester, 'jajan kopi 18rb pake tunai');

    expect(find.text('Input suara'), findsNothing);
    expect(find.text('18.000'), findsOneWidget);
    expect(sumberTerpilih(tester, 'Tunai'), isTrue);

    await lepas(tester);
  });

  testWidgets('ucapan mengisi kategori, bukan hanya nominal dan dompet', (
    tester,
  ) async {
    await pasang(tester);
    await bukaLembar(tester);

    // Daftar kategori belum pernah dibaca layar mana pun sebelum ini. Dulu
    // daftar itu dibaca kosong, sehingga "makan" tidak menemukan kategorinya
    // dan tombol Simpan tetap mati walau nominal dan dompet sudah terisi.
    await ucapkan(tester, 'beli makan ayam alibaba 17000 pakai tunai');

    expect(find.text('17.000'), findsOneWidget);
    final simpan = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Simpan Transaksi'),
    );
    expect(simpan.onPressed, isNotNull);

    await lepas(tester);
  });

  testWidgets('ucapan kedua menggantikan isian ucapan pertama', (tester) async {
    await pasang(tester);

    await bukaLembar(tester);
    await ucapkan(tester, 'jajan kopi 18rb pake tunai');

    await bukaLembar(tester);
    await ucapkan(tester, 'beli bensin 50rb pake bank jago');

    expect(find.text('50.000'), findsOneWidget);
    expect(find.text('18.000'), findsNothing);
    expect(sumberTerpilih(tester, 'Bank Jago'), isTrue);
    expect(sumberTerpilih(tester, 'Tunai'), isFalse);

    await lepas(tester);
  });

  testWidgets('mikrofon kembali diam walau rekaman berakhir tanpa hasil', (
    tester,
  ) async {
    await pasang(tester);
    await bukaLembar(tester);

    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);

    mesin.selesai();
    await tester.pumpAndSettle();

    // Tanpa ucapan lembar tetap terbuka, tetapi tombol tidak lagi merekam.
    expect(find.byIcon(Icons.graphic_eq), findsNothing);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.text('Input suara'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('rekaman berikutnya tetap bisa dimulai', (tester) async {
    await pasang(tester);
    await bukaLembar(tester);

    mesin.selesai();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    await ucapkan(tester, 'beli kopi 20rb pake tunai');

    expect(mesin.kaliMulai, 2);
    expect(find.text('20.000'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('galat mesin suara tampil dan tidak mengisi formulir', (
    tester,
  ) async {
    await pasang(tester);
    await bukaLembar(tester);

    mesin.galat('Ucapan tidak terdengar jelas. Coba ulangi lebih dekat.');
    await tester.pumpAndSettle();

    expect(
      find.text('Ucapan tidak terdengar jelas. Coba ulangi lebih dekat.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await lepas(tester);
  });
}
