import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/transactions/presentation/history_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Searching in Riwayat loads results in pages of 50. Loading the next page
/// must append rows without detaching the list and resetting scroll to the top.
void main() {
  setUpAll(() => initializeDateFormatting(kLocaleId));
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.memory();
    final walletId = await WalletRepository(db).save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 5000000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final category = (await db.select(db.categories).get()).firstWhere(
      (k) => k.name == 'Makan & Minum' && k.type == TransactionType.expense,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.batch((batch) {
      batch.insertAll(db.transactions, [
        for (var i = 0; i < 120; i++)
          TransactionsCompanion.insert(
            id: 'tx-$i',
            type: TransactionType.expense,
            amount: 10000 + i,
            walletId: Value(walletId),
            categoryId: category.id,
            note: Value('Langganan bulanan $i'),
            occurredAt: now - i * 60000,
            createdAt: now,
            updatedAt: now,
          ),
      ]);
    });
  });
  tearDown(() => db.close());

  Future<void> install(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: HistoryPage()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  testWidgets('muat halaman berikutnya tidak melompat ke atas', (tester) async {
    await install(tester);
    await tester.enterText(find.byType(TextField), 'Langganan');
    // Debounce 250 ms then stream emission.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 150));

    final listFinder = find.byType(ListView);
    expect(listFinder, findsOneWidget);
    final controller = tester.widget<ListView>(listFinder).controller!;
    final initialCount = tester
        .widget<ListView>(listFinder)
        .childrenDelegate
        .estimatedChildCount!;
    expect(controller.offset, 0);

    // Scroll down until the pagination threshold is reached.
    await tester.drag(listFinder, const Offset(0, -3500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));

    expect(controller.offset, greaterThan(500));
    final loaded = tester
        .widget<ListView>(find.byType(ListView))
        .childrenDelegate
        .estimatedChildCount!;
    expect(loaded, greaterThan(initialCount));

    // The user can keep scrolling the same list without being thrown to top.
    final offsetBefore = controller.offset;
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    expect(controller.offset, greaterThan(offsetBefore));

    await unmount(tester);
  });
}
