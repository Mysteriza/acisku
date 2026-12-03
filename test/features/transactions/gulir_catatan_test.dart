import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Kolom catatan ada di bawah halaman, jadi papan ketik yang muncul harus
/// disusul dengan menggulir — kalau tidak, kolom yang baru diketuk tertutup.
///
/// Catatan pengujian: sesudah kolom teks difokuskan, jangan memakai
/// `pumpAndSettle`. Kursor yang berkedip menjadwalkan frame terus-menerus
/// sehingga `pumpAndSettle` tidak pernah selesai; penggantinya `pump` dengan
/// durasi tetap, cukup untuk menyelesaikan animasi gulir 200 ms.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    db = AppDatabase.memori();
    final dompet = WalletRepository(db);
    final walletId = await dompet.simpan(
      nama: 'Tunai',
      tipe: TipeDompet.tunai,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final kategori = CategoryRepository(db);
    final makan = await kategori.simpan(
      nama: 'Makan & Minum',
      tipe: TipeTransaksi.pengeluaran,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );

    final transaksi = TransactionRepository(db);
    for (var i = 0; i < 6; i++) {
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 10000 + i,
        walletId: walletId,
        categoryId: makan,
        catatan: 'Catatan $i',
        terjadiPada: DateTime(2026, 10, 20, 8).add(Duration(minutes: i)),
      );
    }
  });

  tearDown(() => db.close());

  /// Ukuran layar uji. Formulir memang lebih panjang dari ini, jadi halaman
  /// bisa digulir — itulah yang hendak diuji.
  const lebar = 400.0;
  const tinggi = 900.0;

  /// Tinggi area yang tertutup papan ketik, dalam piksel logis.
  const tinggiPapanKetik = 300.0;

  Future<void> pasang(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(lebar, tinggi));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: AddTransactionPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  final kolomCatatan = find.ancestor(
    of: find.text('Catatan (opsional)'),
    matching: find.byType(TextField),
  );

  /// Membuang pohon widget sebelum database ditutup.
  ///
  /// Provider masih menonton kueri selama halaman hidup; menutup database
  /// dengan langganan aktif membuat proses uji menggantung.
  Future<void> lepas(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  ScrollController penggulung(WidgetTester tester) =>
      tester.widget<Scrollable>(find.byType(Scrollable).first).controller!;

  testWidgets('papan ketik tidak menutupi kolom catatan yang sedang diisi', (
    tester,
  ) async {
    await pasang(tester);

    // Geser ke bawah supaya kolom catatan terbangun dan bisa diketuk.
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect(kolomCatatan, findsOneWidget);

    await tester.tap(kolomCatatan);
    await tester.pump();

    // Papan ketik muncul: tinggi viewport berkurang 300 dp dari bawah.
    tester.view.viewInsets = FakeViewPadding(
      bottom: tinggiPapanKetik * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final kotak = tester.getRect(kolomCatatan);
    final batasTerlihat = tinggi - tinggiPapanKetik;

    expect(
      kotak.bottom,
      lessThanOrEqualTo(batasTerlihat),
      reason:
          'bawah kolom catatan ${kotak.bottom} harus di atas papan ketik '
          '($batasTerlihat)',
    );
    expect(kotak.top, greaterThanOrEqualTo(0));

    await lepas(tester);
  });

  testWidgets('kolom lain tidak ikut menggulirkan halaman', (tester) async {
    await pasang(tester);

    final gulir = penggulung(tester);
    final awal = gulir.position.pixels;

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      gulir.position.pixels,
      awal,
      reason: 'hanya kolom catatan yang perlu disusul penggulirannya',
    );

    await lepas(tester);
  });
}
