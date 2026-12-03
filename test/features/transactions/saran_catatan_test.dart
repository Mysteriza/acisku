import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/theme/metrics.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Isian cepat catatan: satu baris yang digeser menyamping, ikon kategori tetap
/// tampil walau kategori sudah dipilih, daftar menyempit mengikuti kategori, dan
/// sisanya lewat "Semua catatan".
void main() {
  late AppDatabase db;
  late String walletId;
  late String kategoriMakan;
  late String kategoriTransport;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    db = AppDatabase.memori();
    final dompet = WalletRepository(db);
    walletId = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final kategori = CategoryRepository(db);
    kategoriMakan = await kategori.simpan(
      nama: 'Makan & Minum',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );
    kategoriTransport = await kategori.simpan(
      nama: 'Transportasi',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    );

    // Tujuh catatan Makan & Minum (genap) dan tujuh Transportasi (ganjil).
    final transaksi = TransactionRepository(db);
    final dasar = DateTime(2026, 10, 20, 8);
    for (var i = 0; i < 14; i++) {
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 10000 + i,
        walletId: walletId,
        categoryId: i.isEven ? kategoriMakan : kategoriTransport,
        catatan: 'Makanan $i',
        terjadiPada: dasar.add(Duration(minutes: i)),
      );
    }
  });

  tearDown(() => db.close());

  Future<void> pasang(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: AddTransactionPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> lepas(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  /// Deret pil catatan, satu-satunya deret mendatar di halaman ini.
  final deretPil = find.byWidgetPredicate(
    (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
  );

  /// Label semua pil yang tampil di deret.
  ///
  /// Deretnya hanya memuat sepuluh pil, semuanya dibangun sekaligus, jadi tidak
  /// perlu digeser untuk menghitungnya.
  Set<String> labelPil(WidgetTester tester) {
    return {
      for (final teks in tester.widgetList<Text>(
        find.descendant(of: deretPil, matching: find.byType(Text)),
      ))
        if (teks.data != null) teks.data!,
    };
  }

  /// Label pil menurut urutan tampil, untuk menguji peringkat saran.
  List<String> urutanPil(WidgetTester tester) {
    return [
      for (final teks in tester.widgetList<Text>(
        find.descendant(of: deretPil, matching: find.byType(Text)),
      ))
        if (teks.data != null) teks.data!,
    ];
  }

  /// Kolom catatan di formulir, dikenali dari labelnya.
  final kolomCatatan = find.ancestor(
    of: find.text('Catatan (opsional)'),
    matching: find.byType(TextField),
  );

  testWidgets('pil catatan hanya satu baris, tidak menumpuk ke bawah', (
    tester,
  ) async {
    await pasang(tester);

    expect(find.text('Catatan terakhir'), findsOneWidget);
    expect(deretPil, findsOneWidget);

    // Semua pil berada pada satu garis: tidak ada yang turun ke baris kedua.
    final acuan = tester.getCenter(
      find.widgetWithText(ActionChip, 'Makanan 13'),
    );
    for (final label in labelPil(tester)) {
      if (label == 'Makanan 13') continue;
      final lain = tester.getCenter(find.widgetWithText(ActionChip, label));
      expect(lain.dy, moreOrLessEquals(acuan.dy), reason: label);
    }

    await lepas(tester);
  });

  testWidgets('pil catatan tidak terpotong saat huruf sistem diperbesar', (
    tester,
  ) async {
    // Huruf sistem 1,3× membuat pil lebih tinggi. Tinggi baris harus mengikuti
    // isinya; tinggi yang dipatok memotong pil tanpa melempar galat, jadi yang
    // diuji di sini ukurannya, bukan sekadar absennya exception.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pasang(tester);

    final tinggiBaris = tester.getSize(deretPil).height;
    final tinggiPil = tester
        .getSize(find.widgetWithText(ActionChip, 'Makanan 13'))
        .height;

    expect(tinggiPil, lessThanOrEqualTo(tinggiBaris + 0.5));
    expect(tester.takeException(), isNull);

    await lepas(tester);
  });

  testWidgets('ikon kategori tetap tampil sesudah kategori dipilih', (
    tester,
  ) async {
    await pasang(tester);

    // Setiap pil wajib berikon, sebelum maupun sesudah kategori terisi.
    // Jumlahnya sendiri boleh berubah — daftarnya memang menyempit.
    int pil(int berikon) => berikon;

    final sebelumSemua = tester
        .widgetList<ActionChip>(find.byType(ActionChip))
        .length;
    final sebelumBerikon = tester
        .widgetList<ActionChip>(
          find.byWidgetPredicate((w) => w is ActionChip && w.avatar != null),
        )
        .length;
    expect(pil(sebelumBerikon), sebelumSemua, reason: 'sebelum memilih');
    expect(sebelumSemua, greaterThan(0));

    // Memilih pil mengisi kategori sekaligus; dulu ikonnya ikut hilang.
    await tester.tap(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();

    final sesudahSemua = tester
        .widgetList<ActionChip>(find.byType(ActionChip))
        .length;
    final sesudahBerikon = tester
        .widgetList<ActionChip>(
          find.byWidgetPredicate((w) => w is ActionChip && w.avatar != null),
        )
        .length;
    expect(pil(sesudahBerikon), sesudahSemua, reason: 'sesudah memilih');
    expect(sesudahSemua, greaterThan(0));

    await lepas(tester);
  });

  testWidgets('kategori terpilih menyempitkan daftar catatan', (tester) async {
    await pasang(tester);

    // Awal: catatan kedua kategori bercampur. 12 genap (Makan & Minum),
    // 13 ganjil (Transportasi).
    final sebelum = labelPil(tester);
    expect(sebelum, hasLength(10));
    expect(sebelum.contains('Makanan 12'), isTrue);
    expect(sebelum.contains('Makanan 13'), isTrue);

    await tester.tap(find.widgetWithText(ActionChip, 'Makanan 12'));
    await tester.pumpAndSettle();

    // Sesudah kategori Makan & Minum terisi: hanya tujuh catatan genap.
    final sesudah = labelPil(tester);
    expect(sesudah, hasLength(7));
    expect(
      sesudah.every((label) => int.parse(label.split(' ').last).isEven),
      isTrue,
      reason: 'catatan Transportasi tidak boleh ikut: $sesudah',
    );

    await lepas(tester);
  });

  testWidgets('semua catatan terbuka dalam lembar yang bisa dicari', (
    tester,
  ) async {
    await pasang(tester);

    await tester.tap(find.text('Semua catatan (14)'));
    await tester.pumpAndSettle();

    expect(find.text('Cari catatan'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Makanan 3');
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Makanan 3'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Makanan 4'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, 'Makanan 3'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Makanan 3'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('tombol titik tiga di semua catatan rata kanan', (tester) async {
    await pasang(tester);

    await tester.tap(find.text('Semua catatan (14)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Makanan 3');
    await tester.pumpAndSettle();

    final baris = find.widgetWithText(ListTile, 'Makanan 3');
    final titikTiga = find.descendant(
      of: baris,
      matching: find.byType(IconButton),
    );
    expect(titikTiga, findsOneWidget);

    final kananBaris = tester.getRect(baris).right;
    final kananIkon = tester
        .getRect(
          find.descendant(of: baris, matching: find.byIcon(Icons.more_vert)),
        )
        .right;

    // Sisa ruang di kanan ikon hanya sisa bawaan kotak sentuh 48 dp; kalau
    // melebar lagi, tombolnya kembali tampak menjorok ke tengah.
    expect(
      kananBaris - kananIkon,
      lessThanOrEqualTo(Spacing.lg),
      reason:
          'jarak kanan ikon ${kananBaris - kananIkon} dp, '
          'batasnya ${Spacing.lg} dp',
    );

    // Kotak sentuhnya tidak boleh ikut mengecil.
    expect(tester.getSize(titikTiga).width, greaterThanOrEqualTo(24));

    await lepas(tester);
  });

  testWidgets('mengetik menyaring saran ke catatan yang cocok saja', (
    tester,
  ) async {
    await pasang(tester);

    // "akanan 1" bukan catatan utuh, jadi ini keadaan menyaring.
    await tester.enterText(kolomCatatan, 'akanan 1');
    await tester.pumpAndSettle();

    // Hanya yang memuat ketikan yang disarankan; sisanya dibuang, bukan
    // didorong ke belakang deret.
    final label = labelPil(tester);
    expect(label, isNotEmpty);
    expect(
      label.every((s) => s.toLowerCase().contains('akanan 1')),
      isTrue,
      reason: 'pil di luar ketikan tidak boleh tampil: $label',
    );
    expect(label.contains('Makanan 2'), isFalse);
    expect(find.text('Saran catatan'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('catatan yang sudah utuh diketik mengembalikan daftar terbaru', (
    tester,
  ) async {
    await pasang(tester);

    await tester.enterText(kolomCatatan, 'Makanan 1');
    await tester.pumpAndSettle();

    // Sama dengan sesudah mengetuk saran: deret tidak boleh mengosongkan diri
    // dan memberi tahu "tidak ada yang cocok" padahal pengguna baru memilih.
    expect(find.text('Catatan terakhir'), findsOneWidget);
    expect(labelPil(tester), hasLength(10));
    expect(labelPil(tester).contains('Makanan 13'), isTrue);
    expect(find.text('Tidak ada catatan yang cocok.'), findsNothing);

    await lepas(tester);
  });

  testWidgets('cocok di awal teks didahulukan, cocok di tengah kata terakhir', (
    tester,
  ) async {
    // Urutan penyimpanan sengaja dibalik dari urutan yang diharapkan, supaya
    // yang diuji benar-benar peringkat pencocokan, bukan urutan terbaru.
    await tester.runAsync(() async {
      final transaksi = TransactionRepository(db);
      Future<void> catat(String catatan, int menit) => transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 1000,
        walletId: walletId,
        categoryId: kategoriMakan,
        catatan: catatan,
        terjadiPada: DateTime(2026, 10, 25, 9).add(Duration(minutes: menit)),
      );

      await catat('Bukopi', 0);
      await catat('Es Kopi Susu', 1);
      await catat('Kopi Kenangan', 2);
    });
    await pasang(tester);

    await tester.enterText(kolomCatatan, 'kopi');
    await tester.pumpAndSettle();

    expect(urutanPil(tester), [
      'Kopi Kenangan',
      'Es Kopi Susu',
      'Bukopi',
    ], reason: 'awal teks, lalu awal kata, lalu tengah kata');

    await lepas(tester);
  });

  testWidgets('tanpa hasil, catatan terbaru tetap bisa dipilih manual', (
    tester,
  ) async {
    await pasang(tester);

    await tester.enterText(kolomCatatan, 'zzz');
    await tester.pumpAndSettle();

    // Deret tidak boleh kosong: pengguna yang memutuskan memilih manual tetap
    // butuh pil untuk diketuk. Keterangan di atasnya menjelaskan bahwa pil itu
    // catatan terbaru, bukan hasil pencarian.
    expect(
      find.text('Tidak ada catatan yang cocok. Berikut catatan terbaru.'),
      findsOneWidget,
    );
    expect(find.text('Catatan terakhir'), findsOneWidget);
    expect(labelPil(tester), hasLength(10));

    await tester.tap(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(TextField, 'Makanan 13'),
      findsOneWidget,
      reason: 'pil cadangan harus benar-benar mengisi kolom',
    );

    await lepas(tester);
  });

  testWidgets('tombol semua catatan membawa kata kunci yang sedang diketik', (
    tester,
  ) async {
    await pasang(tester);

    await tester.enterText(kolomCatatan, 'akanan 1');
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('di semua catatan'));
    await tester.pumpAndSettle();

    // Kolom cari di lembar sudah terisi kata kunci yang sama, jadi pengguna
    // melanjutkan pencariannya, bukan mengulang dari awal.
    final cari = tester.widget<TextField>(find.byType(TextField).last);
    expect(cari.controller?.text, 'akanan 1');
    expect(find.widgetWithText(ListTile, 'Makanan 10'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Makanan 2'), findsNothing);

    await lepas(tester);
  });

  testWidgets('menekan lama pil catatan membuka opsi kelola', (tester) async {
    await pasang(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();

    expect(find.text('Ubah catatan'), findsOneWidget);
    expect(find.text('Hapus catatan'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('mengubah catatan dari pil memperbarui daftar', (tester) async {
    await pasang(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah catatan'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Makanan Enak');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan Enak'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsNothing);

    await lepas(tester);
  });

  testWidgets('menghapus catatan mengosongkannya, bukan transaksinya', (
    tester,
  ) async {
    await pasang(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus catatan'));
    await tester.pumpAndSettle();

    // Konfirmasi menyebut akibatnya lebih dulu.
    expect(find.textContaining('Dipakai'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsNothing);
    final tersisa = await db.select(db.transactions).get();
    expect(tersisa, hasLength(14), reason: 'transaksi tidak boleh ikut hilang');

    await lepas(tester);
  });

  testWidgets('catatan transfer muncul di tab Transfer, tidak di Pengeluaran', (
    tester,
  ) async {
    // Dompet kedua diperlukan untuk pemindahan dana.
    final tunai = (await db.select(db.wallets).get()).first;
    final jago = await WalletRepository(db).simpan(
      nama: 'Bank Jago',
      tipe: TipeDompet.bank,
      saldoAwal: 0,
      ikon: 'bank',
      warna: 0xFF1E6B4E,
    );
    await TransactionRepository(db).simpanTransfer(
      dariWalletId: tunai.id,
      keWalletId: jago,
      nominal: 50000,
      catatan: 'Isi Jago',
      terjadiPada: DateTime(2026, 10, 20, 9),
    );

    await pasang(tester);

    // Di tab Pengeluaran, catatan pemindahan dana tidak boleh ikut.
    expect(find.widgetWithText(ActionChip, 'Isi Jago'), findsNothing);

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Isi Jago'), findsOneWidget);
    // Dan catatan pengeluaran tidak bocor ke sini.
    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsNothing);

    await lepas(tester);
  });

  testWidgets('tab Transfer memakai riwayat catatannya sendiri', (
    tester,
  ) async {
    await pasang(tester);

    // Belum ada pemindahan dana, jadi panel catatan tidak muncul di tab
    // Transfer walau catatan pengeluaran ada.
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan terakhir'), findsNothing);

    await lepas(tester);
  });
}
