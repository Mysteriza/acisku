import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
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

/// Note quick fill: one row shifted sideways, fixed category icons
/// appears even if a category has been selected, the list narrows by category, and
/// the rest via "All notes".
void main() {
  late AppDatabase db;
  late String walletId;
  late String categoryEat;
  late String categoryTransport;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    db = AppDatabase.memory();
    final wallet = WalletRepository(db);
    walletId = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final category = CategoryRepository(db);
    categoryEat = await category.save(
      nama: 'Makan & Minum',
      tipe: TransactionType.expense,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );
    categoryTransport = await category.save(
      nama: 'Transportasi',
      tipe: TransactionType.expense,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    );

    // Seven Eating & Drinking records (even) and seven Transportation (odd).
    final transaction = TransactionRepository(db);
    final basic = DateTime(2026, 10, 20, 8);
    for (var i = 0; i < 14; i++) {
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 10000 + i,
        walletId: walletId,
        categoryId: i.isEven ? categoryEat : categoryTransport,
        catatan: 'Makanan $i',
        terjadiPada: basic.add(Duration(minutes: i)),
      );
    }
  });

  tearDown(() => db.close());

  Future<void> install(WidgetTester tester) async {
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

  Future<void> release(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  /// Note pill series, the only horizontal series on this page.
  final seriesPil = find.byWidgetPredicate(
    (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
  );

  /// Label all the pills that appear in the row.
  ///
  /// The series only contains ten pills, all built at once, so no
  /// need to be shifted to calculate it.
  Set<String> labelPil(WidgetTester tester) {
    return {
      for (final text in tester.widgetList<Text>(
        find.descendant(of: seriesPil, matching: find.byType(Text)),
      ))
        if (text.data != null) text.data!,
    };
  }

  /// Label the pills in order of appearance, to test the ranking of suggestions.
  List<String> orderPil(WidgetTester tester) {
    return [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: seriesPil, matching: find.byType(Text)),
      ))
        if (text.data != null) text.data!,
    ];
  }

  /// Note fields on a form, identified by their labels.
  final columnNote = find.ancestor(
    of: find.text('Catatan (opsional)'),
    matching: find.byType(TextField),
  );

  testWidgets('pil catatan hanya satu baris, tidak menumpuk ke bawah', (
    tester,
  ) async {
    await install(tester);

    expect(find.text('Catatan terakhir'), findsOneWidget);
    expect(seriesPil, findsOneWidget);

    // All the pills are on one line: nothing goes down to the second line.
    final acuan = tester.getCenter(
      find.widgetWithText(ActionChip, 'Makanan 13'),
    );
    for (final label in labelPil(tester)) {
      if (label == 'Makanan 13') continue;
      final other = tester.getCenter(find.widgetWithText(ActionChip, label));
      expect(other.dy, moreOrLessEquals(acuan.dy), reason: label);
    }

    await release(tester);
  });

  testWidgets('pil catatan tidak terpotong saat huruf sistem diperbesar', (
    tester,
  ) async {
    // 1.3× system letters make the pill taller. The row height should follow
    // contents; the set height cuts the pill without throwing an error, so that
    // tested here is size, not simply the absence of exceptions.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await install(tester);

    final heightRow = tester.getSize(seriesPil).height;
    final heightPil = tester
        .getSize(find.widgetWithText(ActionChip, 'Makanan 13'))
        .height;

    expect(heightPil, lessThanOrEqualTo(heightRow + 0.5));
    expect(tester.takeException(), isNull);

    await release(tester);
  });

  testWidgets('ikon kategori tetap tampil sesudah kategori dipilih', (
    tester,
  ) async {
    await install(tester);

    // Each pill must have an icon, before or after the category is filled.
    // The numbers themselves may change — the list is indeed narrowing.
    int pil(int icon) => icon;

    final beforeAll = tester
        .widgetList<ActionChip>(find.byType(ActionChip))
        .length;
    final beforeIcon = tester
        .widgetList<ActionChip>(
          find.byWidgetPredicate((w) => w is ActionChip && w.avatar != null),
        )
        .length;
    expect(pil(beforeIcon), beforeAll, reason: 'sebelum memilih');
    expect(beforeAll, greaterThan(0));

    // Selecting pills fills categories all at once; Previously, the icon was also missing.
    await tester.tap(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();

    final afterAll = tester
        .widgetList<ActionChip>(find.byType(ActionChip))
        .length;
    final afterIcon = tester
        .widgetList<ActionChip>(
          find.byWidgetPredicate((w) => w is ActionChip && w.avatar != null),
        )
        .length;
    expect(pil(afterIcon), afterAll, reason: 'sesudah memilih');
    expect(afterAll, greaterThan(0));

    await release(tester);
  });

  testWidgets('kategori terpilih menyempitkan daftar catatan', (tester) async {
    await install(tester);

    // Initial: notes of both categories are mixed. 12 even (Eating & Drinking),
    // 13 odd (Transportation).
    final before = labelPil(tester);
    expect(before, hasLength(10));
    expect(before.contains('Makanan 12'), isTrue);
    expect(before.contains('Makanan 13'), isTrue);

    await tester.tap(find.widgetWithText(ActionChip, 'Makanan 12'));
    await tester.pumpAndSettle();

    // After the Eating & Drinking category is filled in: only seven records are even.
    final after = labelPil(tester);
    expect(after, hasLength(7));
    expect(
      after.every((label) => int.parse(label.split(' ').last).isEven),
      isTrue,
      reason: 'catatan Transportasi tidak boleh ikut: $after',
    );

    await release(tester);
  });

  testWidgets('semua catatan terbuka dalam lembar yang bisa dicari', (
    tester,
  ) async {
    await install(tester);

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

    await release(tester);
  });

  testWidgets('tombol titik tiga di semua catatan rata kanan', (tester) async {
    await install(tester);

    await tester.tap(find.text('Semua catatan (14)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Makanan 3');
    await tester.pumpAndSettle();

    final row = find.widgetWithText(ListTile, 'Makanan 3');
    final pointTiga = find.descendant(
      of: row,
      matching: find.byType(IconButton),
    );
    expect(pointTiga, findsOneWidget);

    final rightRow = tester.getRect(row).right;
    final rightIcon = tester
        .getRect(
          find.descendant(of: row, matching: find.byIcon(Icons.more_vert)),
        )
        .right;

    // The only remaining space to the right of the icon is the default 48 dp touch box; if
    // widens again, the button again appears to protrude towards the middle.
    expect(
      rightRow - rightIcon,
      lessThanOrEqualTo(Spacing.lg),
      reason:
          'jarak kanan ikon ${rightRow - rightIcon} dp, '
          'batasnya ${Spacing.lg} dp',
    );

    // The touch box should not shrink too.
    expect(tester.getSize(pointTiga).width, greaterThanOrEqualTo(24));

    await release(tester);
  });

  testWidgets('mengetik menyaring saran ke catatan yang cocok saja', (
    tester,
  ) async {
    await install(tester);

    // "will 1" is not a complete record, so this is a filter state.
    await tester.enterText(columnNote, 'akanan 1');
    await tester.pumpAndSettle();

    // Only those containing suggested typing; the rest is thrown away, right
    // pushed to the back of the line.
    final label = labelPil(tester);
    expect(label, isNotEmpty);
    expect(
      label.every((s) => s.toLowerCase().contains('akanan 1')),
      isTrue,
      reason: 'pil di luar ketikan tidak boleh tampil: $label',
    );
    expect(label.contains('Makanan 2'), isFalse);
    expect(find.text('Saran catatan'), findsOneWidget);

    await release(tester);
  });

  testWidgets('catatan yang sudah utuh diketik mengembalikan daftar terbaru', (
    tester,
  ) async {
    await install(tester);

    await tester.enterText(columnNote, 'Makanan 1');
    await tester.pumpAndSettle();

    // Same as after tapping the suggestion: the series must not empty itself
    // and notifies "no matches" even though the user just voted.
    expect(find.text('Catatan terakhir'), findsOneWidget);
    expect(labelPil(tester), hasLength(10));
    expect(labelPil(tester).contains('Makanan 13'), isTrue);
    expect(find.text('Tidak ada catatan yang cocok.'), findsNothing);

    await release(tester);
  });

  testWidgets('cocok di awal teks didahulukan, cocok di tengah kata terakhir', (
    tester,
  ) async {
    // The storage order is deliberately reversed from the expected order, so that
    // what is tested is really the matching rank, not the most recent order.
    await tester.runAsync(() async {
      final transaction = TransactionRepository(db);
      Future<void> record(String catatan, int minute) => transaction.save(
        tipe: TransactionType.expense,
        nominal: 1000,
        walletId: walletId,
        categoryId: categoryEat,
        catatan: catatan,
        terjadiPada: DateTime(2026, 10, 25, 9).add(Duration(minutes: minute)),
      );

      await record('Bukopi', 0);
      await record('Es Kopi Susu', 1);
      await record('Kopi Kenangan', 2);
    });
    await install(tester);

    await tester.enterText(columnNote, 'kopi');
    await tester.pumpAndSettle();

    expect(orderPil(tester), [
      'Kopi Kenangan',
      'Es Kopi Susu',
      'Bukopi',
    ], reason: 'awal teks, lalu awal kata, lalu tengah kata');

    await release(tester);
  });

  testWidgets('tanpa hasil, catatan terbaru tetap bisa dipilih manual', (
    tester,
  ) async {
    await install(tester);

    await tester.enterText(columnNote, 'zzz');
    await tester.pumpAndSettle();

    // The row cannot be empty: the user decides to choose manual anyway
    // need a pill to tap. The caption on it explains what the pill is
    // Recent records, not search results.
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

    await release(tester);
  });

  testWidgets('tombol semua catatan membawa kata kunci yang sedang diketik', (
    tester,
  ) async {
    await install(tester);

    await tester.enterText(columnNote, 'akanan 1');
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('di semua catatan'));
    await tester.pumpAndSettle();

    // The search column in the sheet is already filled with the same keywords, so the user
    // continue the search, not start over from the beginning.
    final search = tester.widget<TextField>(find.byType(TextField).last);
    expect(search.controller?.text, 'akanan 1');
    expect(find.widgetWithText(ListTile, 'Makanan 10'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Makanan 2'), findsNothing);

    await release(tester);
  });

  testWidgets('menekan lama pil catatan membuka opsi kelola', (tester) async {
    await install(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();

    expect(find.text('Ubah catatan'), findsOneWidget);
    expect(find.text('Hapus catatan'), findsOneWidget);

    await release(tester);
  });

  testWidgets('mengubah catatan dari pil memperbarui daftar', (tester) async {
    await install(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah catatan'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Makanan Enak');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan Enak'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsNothing);

    await release(tester);
  });

  testWidgets('menghapus catatan mengosongkannya, bukan transaksinya', (
    tester,
  ) async {
    await install(tester);

    await tester.longPress(find.widgetWithText(ActionChip, 'Makanan 13'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus catatan'));
    await tester.pumpAndSettle();

    // Confirmation states the consequences first.
    expect(find.textContaining('Dipakai'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsNothing);
    final remaining = await db.select(db.transactions).get();
    expect(
      remaining,
      hasLength(14),
      reason: 'transaksi tidak boleh ikut hilang',
    );

    await release(tester);
  });

  testWidgets('catatan transfer muncul di tab Transfer, tidak di Pengeluaran', (
    tester,
  ) async {
    // A second wallet is required for funds transfer.
    final cash = (await db.select(db.wallets).get()).first;
    final jago = await WalletRepository(db).save(
      nama: 'Bank Jago',
      tipe: WalletType.bank,
      saldoAwal: 0,
      ikon: 'bank',
      warna: 0xFF1E6B4E,
    );
    await TransactionRepository(db).saveTransfer(
      dariWalletId: cash.id,
      keWalletId: jago,
      nominal: 50000,
      catatan: 'Isi Jago',
      terjadiPada: DateTime(2026, 10, 20, 9),
    );

    await install(tester);

    // In the Expenses tab, funds transfer records should not be included.
    expect(find.widgetWithText(ActionChip, 'Isi Jago'), findsNothing);

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, 'Isi Jago'), findsOneWidget);
    // And expense records don't leak here.
    expect(find.widgetWithText(ActionChip, 'Makanan 13'), findsNothing);

    await release(tester);
  });

  testWidgets('tab Transfer memakai riwayat catatannya sendiri', (
    tester,
  ) async {
    await install(tester);

    // There has been no transfer of funds, so the notes panel does not appear in the tab
    // Transfer even if the expenditure record exists.
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan terakhir'), findsNothing);

    await release(tester);
  });
}
