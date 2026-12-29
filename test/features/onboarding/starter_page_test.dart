import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/onboarding/presentation/starter_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  Future<void> install(WidgetTester tester, {VoidCallback? onDone}) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(home: StarterPage(onDone: onDone ?? () {})),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> release(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Mulai mencatat');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump();
  }

  testWidgets('membuat dompet pertama dan transaksi contoh', (tester) async {
    var done = false;
    await install(tester, onDone: () => done = true);

    expect(find.text('Siapkan dompet pertama'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama dompet'),
      'Tunai',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Saldo awal (opsional)'),
      '500000',
    );
    await tester.pump();

    await submit(tester);

    expect(done, isTrue);
    final wallet = (await db.select(db.wallets).get()).single;
    expect(wallet.name, 'Tunai');
    expect(wallet.initialBalance, 500000);
    final transaction = (await db.select(db.transactions).get()).single;
    expect(transaction.type, TransactionType.expense);
    expect(transaction.amount, 25000);
    expect(transaction.note, 'Makan siang');
    expect(transaction.walletId, wallet.id);
    await release(tester);
  });

  testWidgets('transaksi contoh bisa dimatikan', (tester) async {
    var done = false;
    await install(tester, onDone: () => done = true);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(
      find.widgetWithText(TextField, 'Nominal transaksi contoh'),
      findsNothing,
    );
    await submit(tester);

    expect(done, isTrue);
    expect((await db.select(db.wallets).get()), hasLength(1));
    expect(await db.select(db.transactions).get(), isEmpty);
    await release(tester);
  });

  testWidgets('nama dompet kosong ditolak dengan pesan jelas', (tester) async {
    var done = false;
    await install(tester, onDone: () => done = true);

    await tester.enterText(
      find.widgetWithText(TextField, 'Nama dompet'),
      '   ',
    );
    await tester.pump();
    await submit(tester);

    expect(done, isFalse);
    expect(find.text('Nama dompet wajib diisi.'), findsOneWidget);
    expect(await db.select(db.wallets).get(), isEmpty);
    await release(tester);
  });

  testWidgets('lewati tidak membuat data apa pun', (tester) async {
    var done = false;
    await install(tester, onDone: () => done = true);

    final skip = find.text('Lewati, buat dompet nanti');
    await tester.ensureVisible(skip);
    await tester.pump();
    await tester.tap(skip);
    await tester.pump();

    expect(done, isTrue);
    expect(await db.select(db.wallets).get(), isEmpty);
    await release(tester);
  });

  testWidgets('langsung selesai bila dompet sudah ada', (tester) async {
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            name: 'Ada',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    var done = false;
    await install(tester, onDone: () => done = true);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();

    expect(done, isTrue);
    await release(tester);
  });
}
