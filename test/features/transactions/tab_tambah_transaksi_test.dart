import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:acisku/features/wallets/presentation/dompet_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Satu layar untuk tiga urusan: uang keluar, uang masuk, dan transfer antar
/// dompet. Transfer pindah ke sini dari tombol di kartu saldo.
///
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

  testWidgets('tanpa dompet, formulir menawarkan pembuatan dompet', (
    tester,
  ) async {
    await pasang(tester);

    // Panduan lama menyuruh "buat dompet dulu di Beranda", padahal Beranda
    // tidak punya pembuatan dompet. Yang tampil sekarang harus jalan keluar.
    expect(find.textContaining('Buat dompet dulu di Beranda'), findsNothing);
    expect(find.text('Buat dompet'), findsOneWidget);
    expect(
      find.textContaining('Belum ada dompet'),
      findsOneWidget,
      reason: 'keadaan kosong harus dijelaskan',
    );

    await lepas(tester);
  });

  testWidgets('tombol Buat dompet membuka formulir dompet', (tester) async {
    await pasang(tester);

    await tester.tap(find.text('Buat dompet'));
    await tester.pumpAndSettle();

    // Lembar dompet punya judul dan tombol simpan sendiri.
    expect(find.text('Dompet baru'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Simpan'), findsOneWidget);

    await lepas(tester);
  });

  testWidgets('formulir dompet mengembalikan id dompet yang disimpan', (
    tester,
  ) async {
    String? hasil;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    hasil = await tampilkanFormDompet(context);
                  },
                  child: const Text('buka dompet'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka dompet'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama dompet'),
      'Tunai',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    // Penyimpanan dan penyegaran widget memakai async sungguhan; beri waktu
    // nyata dulu sebelum memeriksa hasilnya.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pumpAndSettle();

    final tersimpan = (await db.select(db.wallets).get()).single;
    expect(hasil, tersimpan.id);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('dompet yang baru dibuat langsung terpilih', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pasang(tester);

    await tester.tap(find.text('Buat dompet'));
    await tester.pumpAndSettle();

    // Kolom nama di lembar dompet, bukan kolom nominal milik halaman di
    // bawahnya: halaman tetap ada di pohon widget selama lembar terbuka.
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama dompet'),
      'Tunai',
    );
    await tester.pumpAndSettle();

    // Tombol simpan ada di bawah lembar; pastikan terlihat dulu supaya
    // ketukannya benar-benar mengenai tombol.
    final simpan = find.widgetWithText(FilledButton, 'Simpan');
    await tester.ensureVisible(simpan);
    await tester.pumpAndSettle();
    await tester.tap(simpan);
    await tester.pumpAndSettle();
    // Penyimpanan dan penyegaran widget memakai async sungguhan; beri waktu
    // nyata dulu sebelum memeriksa hasilnya.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pumpAndSettle();

    // Kembali ke formulir dengan dompet baru sudah terpilih.
    expect(find.text('Buat dompet'), findsNothing);
    expect(find.text('Tunai'), findsOneWidget);
    expect(
      sumberTerpilih(tester, 'Tunai'),
      isTrue,
      reason: 'dompet baru harus langsung terpilih',
    );

    await lepas(tester);
  });

  testWidgets('target tabungan terlipat sampai kepalanya dibuka', (
    tester,
  ) async {
    await WalletRepository(db).simpan(
      nama: 'Tunai',
      tipe: 'tunai',
      saldoAwal: 100000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    await GoalRepository(db).simpan(
      nama: 'Motor Baru',
      targetNominal: 20000000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    await pasang(tester);

    // Dompet terbuka secara bawaan; target tabungan terlipat karena jarang
    // dipakai sebagai sumber pengeluaran.
    expect(find.text('Dompet'), findsOneWidget);
    expect(find.text('Tunai'), findsOneWidget);
    expect(find.text('Target tabungan'), findsOneWidget);
    expect(find.text('Motor Baru'), findsNothing);
    expect(find.text('1 target'), findsOneWidget);

    await tester.tap(find.text('Target tabungan'));
    await tester.pumpAndSettle();

    expect(find.text('Motor Baru'), findsOneWidget);

    await lepas(tester);
  });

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
