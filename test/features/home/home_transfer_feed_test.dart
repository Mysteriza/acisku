import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/home/presentation/home_page.dart';
import 'package:acisku/features/transactions/data/asset_transfer.dart';
import 'package:acisku/features/transactions/presentation/history_page.dart';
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
    final walletId = await WalletRepository(db).save(
      name: 'Bank Jago',
      type: WalletType.bank,
      initialBalance: 1000000,
      icon: 'account_balance',
      color: 0xFF3F6B7D,
    );
    final goalId = await GoalRepository(db).save(
      name: 'Beli Laptop',
      targetAmount: 5000000,
      icon: 'laptop',
      color: 0xFF1E6B4E,
    );
    await AssetTransferRepository(db).transfer(
      from: TransferAccountRef.wallet(walletId),
      to: TransferAccountRef.savingGoal(goalId),
      amount: 75000,
      note: 'Nabung rutin',
      occurredAt: DateTime.now(),
    );
  });
  tearDown(() => db.close());

  Future<void> install(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(home: page),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> release(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  testWidgets('pindah saldo tampil di Transaksi Hari Ini', (tester) async {
    await install(tester, const HomePage());

    expect(find.text('Pindah saldo'), findsOneWidget);
    expect(find.textContaining('Bank Jago → Beli Laptop'), findsOneWidget);
    expect(find.textContaining('Nabung rutin'), findsOneWidget);
    expect(find.text('Rp75.000'), findsOneWidget);

    await release(tester);
  });

  testWidgets('pindah saldo juga tampil di Riwayat harian', (tester) async {
    await install(tester, const HistoryPage());

    expect(find.text('Pindah saldo'), findsOneWidget);
    expect(find.textContaining('Bank Jago → Beli Laptop'), findsOneWidget);
    expect(find.text('Rp75.000'), findsOneWidget);

    await release(tester);
  });
}
