import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/reports/presentation/reports_page.dart';
import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Report figures are calculated in one go, not followed via stream. Reports Tab
/// is never released while the application is live, so without its own trigger
/// The numbers that have appeared will remain stale after the user records the transaction.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  /// Removing the widget tree in the test zone, to close stream drift
  /// do not leave the timer hanging when the test is complete.
  Future<void> release(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  /// Some pump duration instead of `pumpAndSettle`: report graph
  /// short animation, and wait for "all is quiet" here is not necessary.
  Future<void> forward(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> install(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: const MaterialApp(home: ReportsPage()),
      ),
    );
    await forward(tester);
  }

  /// Writes a single expense directly to the database, as recorded
  /// from the Add Transaction page.
  Future<void> recordExpense(int nominal) async {
    final cap = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            nama: 'Tunai',
            dibuatPada: cap,
            diubahPada: cap,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'k1',
            nama: 'Makan & Minum',
            tipe: TransactionType.expense,
            ikon: 'restaurant',
            warna: 0xFFE07A5F,
            dibuatPada: cap,
            diubahPada: cap,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 't$cap',
            tipe: TransactionType.expense,
            nominal: nominal,
            walletId: Value('w1'),
            categoryId: 'k1',
            terjadiPada: cap,
            dibuatPada: cap,
            diubahPada: cap,
          ),
        );
  }

  testWidgets('laporan menghitung ulang setelah transaksi baru dicatat', (
    tester,
  ) async {
    await install(tester);
    expect(find.textContaining('Belum ada transaksi'), findsOneWidget);

    await recordExpense(25000);
    await forward(tester);

    expect(find.text('Transaksi'), findsOneWidget);
    expect(
      find.text('1'),
      findsOneWidget,
      reason: 'laporan harus ikut berubah tanpa menunggu ganti periode',
    );
    expect(find.text('Rp25.000'), findsWidgets);

    await release(tester);
  });

  testWidgets('perubahan kategori juga memicu hitung ulang', (tester) async {
    await recordExpense(10000);
    await install(tester);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    // The category name also appears on the donut; renaming it should be visible.
    await (db.update(db.categories)..where((c) => c.id.equals('k1'))).write(
      const CategoriesCompanion(nama: Value('Jajan')),
    );
    await forward(tester);

    // The category name appears on the donut and in the list of largest expenses.
    expect(find.text('Jajan'), findsWidgets);

    await release(tester);
  });
}
