import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// The notes column is at the bottom of the page, so the keyboard that appears should be
/// followed by scrolling — otherwise the newly tapped column closes.
///
/// Test note: once a text field is focused, do not use it
/// `pumpAndSettle`. The flashing cursor schedules frames continuously
/// so `pumpAndSettle` never finishes; replace `pump` with
/// fixed duration, enough to complete a 200 ms scroll animation.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    db = AppDatabase.memory();
    final wallet = WalletRepository(db);
    final walletId = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 1000000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    final category = CategoryRepository(db);
    final eat = await category.save(
      nama: 'Makan & Minum',
      tipe: TransactionType.expense,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );

    final transaction = TransactionRepository(db);
    for (var i = 0; i < 6; i++) {
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 10000 + i,
        walletId: walletId,
        categoryId: eat,
        catatan: 'Catatan $i',
        terjadiPada: DateTime(2026, 10, 20, 8).add(Duration(minutes: i)),
      );
    }
  });

  tearDown(() => db.close());

  /// Test screen size. The form is indeed longer than this, so it's pages
  /// scrollable — that's what we're testing.
  const width = 400.0;
  const height = 900.0;

  /// The height of the area covered by the keyboard, in logical pixels.
  const heightBoardType = 300.0;

  Future<void> install(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(width, height));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: AddTransactionPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  final columnNote = find.ancestor(
    of: find.text('Catatan (opsional)'),
    matching: find.byType(TextField),
  );

  /// Removes the widget tree before the database is closed.
  ///
  /// The provider still watches the query as long as the page is live; close the database
  /// with an active subscription makes the test process hang.
  Future<void> release(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  ScrollController winder(WidgetTester tester) =>
      tester.widget<Scrollable>(find.byType(Scrollable).first).controller!;

  testWidgets('papan ketik tidak menutupi kolom catatan yang sedang diisi', (
    tester,
  ) async {
    await install(tester);

    // Swipe down so that the notes column appears and can be tapped.
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect(columnNote, findsOneWidget);

    await tester.tap(columnNote);
    await tester.pump();

    // The keyboard appears: the viewport height is reduced by 300 dp from the bottom.
    tester.view.viewInsets = FakeViewPadding(
      bottom: heightBoardType * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final box = tester.getRect(columnNote);
    final limitVisible = height - heightBoardType;

    expect(
      box.bottom,
      lessThanOrEqualTo(limitVisible),
      reason:
          'bawah kolom catatan ${box.bottom} harus di atas papan ketik '
          '($limitVisible)',
    );
    expect(box.top, greaterThanOrEqualTo(0));

    await release(tester);
  });

  testWidgets('kolom lain tidak ikut menggulirkan halaman', (tester) async {
    await install(tester);

    final scroll = winder(tester);
    final start = scroll.position.pixels;

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      scroll.position.pixels,
      start,
      reason: 'hanya kolom catatan yang perlu disusul penggulirannya',
    );

    await release(tester);
  });
}
