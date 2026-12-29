import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/goals/presentation/goal_form_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// The Transfer shortcut on a target card opens the same unified transfer
/// form as Tambah Transaksi, prefilled with that target as the source.
void main() {
  setUpAll(() => initializeDateFormatting(kLocaleId));
  late AppDatabase db;
  late GoalRepository repo;
  late String fromId;
  late String toId;

  setUp(() async {
    db = AppDatabase.memory();
    repo = GoalRepository(db);
    fromId = await repo.save(
      name: 'Liburan',
      targetAmount: 500000,
      icon: 'flight',
      color: 0xFF1E6B4E,
    );
    toId = await repo.save(
      name: 'Motor Baru',
      targetAmount: 1000000,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    await repo.addFund(goalId: fromId, amount: 200000);
  });

  tearDown(() => db.close());

  Future<void> install(WidgetTester tester, {double textScale = 1}) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 900),
              textScaler: TextScaler.linear(textScale),
            ),
            child: const GoalFormPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openTransfer(WidgetTester tester) async {
    await tester.tap(find.text('Transfer').first);
    await tester.pumpAndSettle();
    expect(find.text('Simpan Transfer'), findsOneWidget);
  }

  Future<void> pickDestination(WidgetTester tester) async {
    await tester.tap(find.text('Target tabungan').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Motor Baru').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Motor Baru').last);
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  Future<int> collected(String goalId) async {
    final progress = await repo.watchProgress().first;
    return progress.firstWhere((p) => p.goalId == goalId).collected;
  }

  testWidgets('transfer dari kartu target memindahkan dana antar target', (
    tester,
  ) async {
    await install(tester);
    await openTransfer(tester);

    // Source is prefilled from the card that opened the form.
    expect(find.text('Liburan'), findsOneWidget);
    await pickDestination(tester);
    await tester.enterText(find.byType(TextField).first, '120000');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Transfer'));
    await tester.pump();
    // syncWidget refreshes the home widget after saving; the plugin channel
    // is absent in tests, so advance past its timeout before the page closes.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('Kelola Target'), findsOneWidget);
    expect(await collected(fromId), 80000);
    expect(await collected(toId), 120000);
    await unmount(tester);
  });

  testWidgets('transfer menolak nominal melebihi dana sumber', (tester) async {
    await install(tester);
    await openTransfer(tester);
    await pickDestination(tester);
    await tester.enterText(find.byType(TextField).first, '999999');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Transfer'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tidak bisa mentransfer'), findsOneWidget);
    expect(await collected(fromId), 200000);
    expect(await collected(toId), 0);
    await unmount(tester);
  });

  testWidgets('kartu dan formulir transfer tidak meluber pada huruf 2x', (
    tester,
  ) async {
    await install(tester, textScale: 2);
    expect(tester.takeException(), isNull);

    await openTransfer(tester);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });
}
