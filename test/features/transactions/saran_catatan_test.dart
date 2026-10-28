import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Isian cepat catatan: sepuluh chip dulu, sisanya lewat "Semua catatan", dan
/// daftarnya menyempit mengikuti kategori yang sedang dipilih.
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

  testWidgets('hanya sepuluh catatan tampil, sisanya lewat Semua catatan', (
    tester,
  ) async {
    await pasang(tester);

    expect(find.text('Catatan terakhir'), findsOneWidget);
    // Empat belas catatan tersimpan, sepuluh ditampilkan.
    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Makanan 3'), findsNothing);
    expect(find.text('Semua catatan (14)'), findsOneWidget);

    await tester.tap(find.text('Semua catatan (14)'));
    await tester.pumpAndSettle();

    // Lembar semua catatan memuat yang tidak tampil sebagai chip.
    expect(find.text('Cari catatan'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Makanan 3'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('memilih catatan dari lembar mengisi kolomnya', (tester) async {
    await pasang(tester);

    await tester.tap(find.text('Semua catatan (14)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Makanan 3'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Makanan 3'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('kategori terpilih menyempitkan daftar catatan', (tester) async {
    await pasang(tester);

    // Kategori belum dipilih: catatan dari kedua kategori bercampur.
    // Catatan genap = Makan & Minum, ganjil = Transportasi.
    expect(find.widgetWithText(ActionChip, 'Makanan 12'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Makanan 11'), findsOneWidget);

    // Mengetuk chip mengisi kolom dan kategorinya sekaligus (belajar dari
    // riwayat); sesudah itu daftar hanya berisi kategori yang sama.
    await tester.tap(find.widgetWithText(ActionChip, 'Makanan 12'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan 10'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Makanan 11'), findsNothing);

    await lepas(tester);
  });

  testWidgets('menekan lama pil catatan membuka opsi kelola', (tester) async {
    await pasang(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 12'));
    await tester.pumpAndSettle();

    expect(find.text('Ubah catatan'), findsOneWidget);
    expect(find.text('Hapus catatan'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('mengubah catatan dari pil memperbarui daftar', (tester) async {
    await pasang(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah catatan'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Makanan Enak');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan Enak'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Makanan 12'), findsNothing);

    await lepas(tester);
  });

  testWidgets('menghapus catatan mengosongkannya, bukan transaksinya', (
    tester,
  ) async {
    await pasang(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus catatan'));
    await tester.pumpAndSettle();

    // Konfirmasi menyebut akibatnya lebih dulu.
    expect(find.textContaining('Dipakai'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan 12'), findsNothing);
    final tersisa = await db.select(db.transactions).get();
    expect(tersisa, hasLength(14), reason: 'transaksi tidak boleh ikut hilang');

    await lepas(tester);
  });
}
