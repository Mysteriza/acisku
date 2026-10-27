import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Satu layar untuk tiga urusan: uang keluar, uang masuk, dan transfer antar
/// dompet. Transfer pindah ke sini dari tombol di kartu saldo.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memori());
  tearDown(() => db.close());

  Future<void> pasang(WidgetTester tester, {String? transaksiId}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(home: AddTransactionPage(transaksiId: transaksiId)),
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

  testWidgets('label tab tidak terpotong di layar sempit', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pasang(tester);

    // Satu baris labelLarge ±20 px. Kalau label terlipat, tingginya berlipat
    // dan segmen memotongnya di bawah — itu yang dulu terjadi.
    for (final label in ['Pengeluaran', 'Pemasukan', 'Transfer']) {
      expect(
        tester.getSize(find.text(label)).height,
        lessThan(30),
        reason: label,
      );
    }

    // Huruf sistem diperbesar: tetap satu baris. Boleh memendek dengan elipsis,
    // yang penting tidak terlipat lalu terpotong.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    for (final label in ['Pengeluaran', 'Pemasukan', 'Transfer']) {
      expect(
        tester.getSize(find.text(label)).height,
        lessThan(38),
        reason: '$label pada huruf 1,3x',
      );
    }

    await lepas(tester);
  });

  testWidgets('tab transfer tersedia dan menggantikan dompet + kategori', (
    tester,
  ) async {
    await pasang(tester);

    expect(find.text('Pengeluaran'), findsOneWidget);
    expect(find.text('Pemasukan'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Dari dompet'), findsNothing);

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    // Transfer memilih dua dompet, tanpa kategori.
    expect(find.text('Dari dompet'), findsOneWidget);
    expect(find.text('Ke dompet'), findsOneWidget);
    expect(find.text('Kategori'), findsNothing);
    expect(find.text('Simpan Transfer'), findsOneWidget);

    await tester.tap(find.text('Pengeluaran'));
    await tester.pumpAndSettle();

    expect(find.text('Dari dompet'), findsNothing);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Simpan Transaksi'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('tiga tab muat tanpa meluber di layar 360 dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Huruf sistem yang diperbesar tidak boleh membuat tab saling menindih.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pasang(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Pengeluaran'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('mengubah transaksi lama tidak menawarkan tab transfer', (
    tester,
  ) async {
    await pasang(tester, transaksiId: 'tidak-ada');

    expect(find.text('Ubah Transaksi'), findsOneWidget);
    expect(find.text('Pengeluaran'), findsOneWidget);
    // Baris transaksi tidak bisa berpindah ke tabel transfer.
    expect(find.text('Transfer'), findsNothing);

    await lepas(tester);
  });
}
