import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/reports/presentation/reports_page.dart';
import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Angka laporan dihitung sekali jalan, bukan diikuti lewat stream. Tab Laporan
/// tidak pernah dilepas selama aplikasi hidup, jadi tanpa pemicu tersendiri
/// angka yang sudah tampil akan tetap basi setelah pengguna mencatat transaksi.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memori());
  tearDown(() => db.close());

  /// Melepas pohon widget di dalam zona tes, supaya penutupan stream drift
  /// tidak meninggalkan timer yang menggantung saat tes selesai.
  Future<void> lepas(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  /// Beberapa pump berdurasi sebagai ganti `pumpAndSettle`: grafik laporan
  /// beranimasi singkat, dan menunggu "semua tenang" di sini tidak perlu.
  Future<void> maju(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> pasang(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: ReportsPage()),
      ),
    );
    await maju(tester);
  }

  /// Menulis satu pengeluaran langsung ke database, seperti hasil pencatatan
  /// dari halaman Tambah Transaksi.
  Future<void> catatPengeluaran(int nominal) async {
    final cap = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            nama: 'Tunai',
            dibuatPada: cap,
            diubahPada: cap,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'k1',
            nama: 'Makan & Minum',
            tipe: TipeTransaksi.pengeluaran,
            ikon: 'restaurant',
            warna: 0xFFE07A5F,
            dibuatPada: cap,
            diubahPada: cap,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 't$cap',
            tipe: TipeTransaksi.pengeluaran,
            nominal: nominal,
            walletId: Value('w1'),
            categoryId: 'k1',
            terjadiPada: cap,
            dibuatPada: cap,
            diubahPada: cap,
          ),
        );
  }

  testWidgets('laporan menghitung ulang setelah transaksi baru dicatat', (
    tester,
  ) async {
    await pasang(tester);
    expect(find.textContaining('Belum ada transaksi'), findsOneWidget);

    await catatPengeluaran(25000);
    await maju(tester);

    expect(find.text('Transaksi'), findsOneWidget);
    expect(
      find.text('1'),
      findsOneWidget,
      reason: 'laporan harus ikut berubah tanpa menunggu ganti periode',
    );
    expect(find.text('Rp25.000'), findsWidgets);

    await lepas(tester);
  });

  testWidgets('perubahan kategori juga memicu hitung ulang', (tester) async {
    await catatPengeluaran(10000);
    await pasang(tester);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    // Nama kategori ikut tampil di donut; mengganti namanya harus terlihat.
    await (db.update(db.categories)..where((c) => c.id.equals('k1'))).write(
      const CategoriesCompanion(nama: Value('Jajan')),
    );
    await maju(tester);

    // Nama kategori muncul di donut dan di daftar pengeluaran terbesar.
    expect(find.text('Jajan'), findsWidgets);

    await lepas(tester);
  });
}
