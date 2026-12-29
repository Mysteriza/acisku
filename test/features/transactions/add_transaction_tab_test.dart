import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:acisku/features/wallets/presentation/wallet_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// One screen for three things: money out, money in, and transfer between
/// wallet. Transfers move here from the button on the balance card.
///
/// Fund source selections are ticked on their own row, not properties
/// `selected` belongs to the chip.
bool sourceChosen(WidgetTester tester, String name) {
  final row = find
      .ancestor(of: find.text(name), matching: find.byType(InkWell))
      .first;
  return tester
      .widgetList(find.descendant(of: row, matching: find.byIcon(Icons.check)))
      .isNotEmpty;
}

void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  Future<void> install(WidgetTester tester, {String? transactionId}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(
          home: AddTransactionPage(transactionId: transactionId),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Removing the widget tree in the test zone, to close stream drift
  /// do not leave the timer hanging when the test is complete.
  Future<void> release(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  testWidgets('tanpa dompet, formulir menawarkan pembuatan dompet', (
    tester,
  ) async {
    await install(tester);

    // The old guide said to "create a wallet first on Home", even though Home
    // don't have wallet making. Those who appear must now leave.
    expect(find.textContaining('Buat dompet dulu di Beranda'), findsNothing);
    expect(find.text('Buat dompet'), findsOneWidget);
    expect(
      find.textContaining('Belum ada dompet'),
      findsOneWidget,
      reason: 'keadaan kosong harus dijelaskan',
    );

    await release(tester);
  });

  testWidgets('tombol Buat dompet membuka formulir dompet', (tester) async {
    await install(tester);

    await tester.tap(find.text('Buat dompet'));
    await tester.pumpAndSettle();

    // The wallet sheet has its own title and save button.
    expect(find.text('Dompet baru'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Simpan'), findsOneWidget);

    await release(tester);
  });

  testWidgets('formulir dompet mengembalikan id dompet yang disimpan', (
    tester,
  ) async {
    String? results;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    results = await showFormWallet(context);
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
    // Widget saving and refreshing uses true async; give it time
    // real first before checking the results.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pumpAndSettle();

    final saved = (await db.select(db.wallets).get()).single;
    expect(results, saved.id);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('dompet yang baru dibuat langsung terpilih', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await install(tester);

    await tester.tap(find.text('Buat dompet'));
    await tester.pumpAndSettle();

    // The name column on the wallet sheet, not the amount column belonging to the page on
    // bottom: the page remains in the widget tree as long as the sheet is open.
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama dompet'),
      'Tunai',
    );
    await tester.pumpAndSettle();

    // The save button is at the bottom of the sheet; make sure you look first
    // the beats really hit the keys.
    final save = find.widgetWithText(FilledButton, 'Simpan');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    // Widget saving and refreshing uses true async; give it time
    // real first before checking the results.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pumpAndSettle();

    // Return to the form with the new wallet selected.
    expect(find.text('Buat dompet'), findsNothing);
    expect(find.text('Tunai'), findsOneWidget);
    expect(
      sourceChosen(tester, 'Tunai'),
      isTrue,
      reason: 'dompet baru harus langsung terpilih',
    );

    await release(tester);
  });

  testWidgets('target tabungan terlipat sampai kepalanya dibuka', (
    tester,
  ) async {
    await WalletRepository(db).save(
      name: 'Tunai',
      type: 'cash',
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await GoalRepository(db).save(
      name: 'Motor Baru',
      targetAmount: 20000000,
      icon: 'savings',
      color: 0xFF1E6B4E,
    );

    await install(tester);

    // The wallet opens by default; savings targets are folded because they are rare
    // used as a source of expenditure.
    expect(find.text('Dompet'), findsOneWidget);
    expect(find.text('Tunai'), findsOneWidget);
    expect(find.text('Target tabungan'), findsOneWidget);
    expect(find.text('Motor Baru'), findsNothing);
    expect(find.text('1 target'), findsOneWidget);

    await tester.tap(find.text('Target tabungan'));
    await tester.pumpAndSettle();

    expect(find.text('Motor Baru'), findsOneWidget);

    await release(tester);
  });

  testWidgets('label tab tidak terpotong di layar sempit', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await install(tester);

    // One line labelLarge ±20 px. If the label is folded, the height doubles
    // and the segment cuts it off at the bottom — that's what used to happen.
    for (final label in ['Pengeluaran', 'Pemasukan', 'Transfer']) {
      expect(
        tester.getSize(find.text(label)).height,
        lessThan(30),
        reason: label,
      );
    }

    // Enlarged system letters: remain one line. Can be shortened with an ellipsis,
    // The important thing is that it doesn't fold and then get cut.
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

    await release(tester);
  });

  testWidgets('tab transfer tersedia dan menggantikan dompet + kategori', (
    tester,
  ) async {
    await WalletRepository(db).save(
      name: 'Tunai',
      type: 'cash',
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await WalletRepository(db).save(
      name: 'Bank',
      type: 'bank',
      initialBalance: 200000,
      icon: 'bank',
      color: 0xFF1E6B4E,
    );
    await install(tester);

    expect(find.text('Pengeluaran'), findsOneWidget);
    expect(find.text('Pemasukan'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Dari'), findsNothing);

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    // Transfer selects two accounts, no category.
    expect(find.text('Dari'), findsOneWidget);
    expect(find.text('Ke'), findsOneWidget);
    expect(find.text('Dompet'), findsNWidgets(2));
    expect(find.text('Kategori'), findsNothing);
    expect(find.text('Simpan Transfer'), findsOneWidget);

    await tester.tap(find.text('Pengeluaran'));
    await tester.pumpAndSettle();

    expect(find.text('Dari'), findsNothing);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Simpan Transaksi'), findsOneWidget);

    await release(tester);
  });

  testWidgets('tiga tab muat tanpa meluber di layar 360 dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Enlarged system letters should not allow tabs to overlap.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await install(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Pengeluaran'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);

    await release(tester);
  });

  testWidgets('mengubah transaksi lama tidak menawarkan tab transfer', (
    tester,
  ) async {
    await install(tester, transactionId: 'tidak-ada');

    expect(find.text('Ubah Transaksi'), findsOneWidget);
    expect(find.text('Pengeluaran'), findsOneWidget);
    // Transaction rows cannot move to the transfer table.
    expect(find.text('Transfer'), findsNothing);

    await release(tester);
  });
}
