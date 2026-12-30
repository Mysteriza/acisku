import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/home/presentation/home_page.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Balance cards are hidden by default, but transaction amounts in today's
/// history keep showing normally.
void main() {
  setUpAll(() => initializeDateFormatting(kLocaleId));
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.memory();
    final walletId = await WalletRepository(db).save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 500000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final category = (await db.select(db.categories).get()).firstWhere(
      (k) => k.name == 'Makan & Minum' && k.type == TransactionType.expense,
    );
    await TransactionRepository(db).save(
      type: TransactionType.expense,
      amount: 25000,
      walletId: walletId,
      categoryId: category.id,
      note: 'Makan siang',
      occurredAt: DateTime.now(),
    );
  });
  tearDown(() => db.close());

  testWidgets('card tersembunyi default, nominal transaksi tetap terlihat', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: HomePage()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.textContaining('Rp••••••'), findsWidgets);
    expect(find.text('Masuk Rp0'), findsOneWidget);
    expect(find.text('Keluar Rp25.000'), findsOneWidget);
    expect(find.text('Nominal disembunyikan.'), findsNothing);
    expect(find.text('-Rp25.000'), findsOneWidget);
    expect(find.textContaining('Makan siang'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
