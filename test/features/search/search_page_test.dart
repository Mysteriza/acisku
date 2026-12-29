import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/search/presentation/search_page.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting(kLocaleId));
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.memory();
    final wallets = WalletRepository(db);
    final walletId = await wallets.save(
      name: 'Dompet Utama',
      type: 'cash',
      initialBalance: 500000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final category = (await db.select(db.categories).get()).firstWhere(
      (k) => k.type == TransactionType.expense && k.name == 'Makan & Minum',
    );
    await TransactionRepository(db).save(
      type: TransactionType.expense,
      amount: 25000,
      walletId: walletId,
      categoryId: category.id,
      note: 'makan siang',
      occurredAt: DateTime.now(),
    );
    await GoalRepository(db).save(
      name: 'Liburan Bali',
      targetAmount: 2000000,
      icon: 'flight',
      color: 0xFF1E6B4E,
    );
  });
  tearDown(() => db.close());

  Future<void> install(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: SearchPage()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> search(WidgetTester tester, String word) async {
    await tester.enterText(find.byType(TextField), word);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('menampilkan keadaan awal dan hasil per grup', (tester) async {
    await install(tester);
    expect(find.text('Cari di seluruh catatan'), findsOneWidget);

    await search(tester, 'makan');
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.textContaining('makan siang'), findsOneWidget);

    await search(tester, 'liburan');
    expect(find.text('Target tabungan'), findsOneWidget);
    expect(find.text('Liburan Bali'), findsOneWidget);

    await search(tester, 'utama');
    expect(find.text('Dompet'), findsOneWidget);
    expect(find.text('Dompet Utama'), findsOneWidget);

    await search(tester, 'tidakada');
    expect(find.textContaining('Tidak ada hasil'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
