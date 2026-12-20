import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:acisku/services/voice/speech_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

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

/// Fake sound machine: imitates recordings without a microphone.
class _MachineFake implements MachineSound {
  void Function()? _done;
  void Function(String)? _error;
  void Function(String)? _results;

  int kaliStart = 0;
  int kaliPrepare = 0;

  /// The first round failed to get ready; the second round was successful.
  bool failedReadyFirst = false;

  @override
  Future<bool> prepare({
    required void Function() momentDone,
    void Function(String message)? momentError,
  }) async {
    kaliPrepare++;
    _done = momentDone;
    _error = momentError;
    if (failedReadyFirst && kaliPrepare == 1) return false;
    return true;
  }

  @override
  Future<void> start(void Function(String) onResults) async {
    kaliStart++;
    _results = onResults;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}

  /// Recognition results, then the session is completed like a real machine.
  void utterance(String text) {
    _results?.call(text);
    _done?.call();
  }

  /// The session ends without success.
  void done() => _done?.call();

  void error(String message) => _error?.call(message);
}

void main() {
  late AppDatabase db;
  late _MachineFake machine;

  setUpAll(() => initializeDateFormatting(kLocaleId));

  setUp(() async {
    db = AppDatabase.memory();
    machine = _MachineFake();
    final wallet = WalletRepository(db);
    await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 1000000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await wallet.save(
      name: 'Bank Jago',
      type: WalletType.bank,
      initialBalance: 500000,
      icon: 'account_balance',
      color: 0xFF17513C,
    );
    final category = CategoryRepository(db);
    await category.save(
      name: 'Makan & Minum',
      type: TransactionType.expense,
      icon: 'restaurant',
      color: 0xFFB4553C,
    );
    await category.save(
      name: 'Transportasi',
      type: TransactionType.expense,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  /// Installing a test page.
  Future<void> install(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(home: AddTransactionPage(machineSound: machine)),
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

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.mic_none));
    await tester.pumpAndSettle();
  }

  /// Say something then wait for the form to be completely filled out.
  ///
  /// The sheet is closed first, and after that the form waits for the wallet list
  /// as well as categories from the database. One `pumpAndSettle` is not enough.
  Future<void> say(WidgetTester tester, String text) async {
    machine.utterance(text);
    for (var i = 0; i < 5; i++) {
      await tester.pumpAndSettle();
    }
  }

  testWidgets('tombol mic menyiapkan ulang saat mesin belum siap', (
    tester,
  ) async {
    machine.failedReadyFirst = true;
    await install(tester);
    await openSheet(tester);

    // The first round failed: the button did not record, but the reason was visible.
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(
      find.textContaining('Pengenalan suara HP tidak aktif'),
      findsOneWidget,
    );

    // The next tap resets then starts recording.
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();

    expect(machine.kaliPrepare, 2);
    expect(machine.kaliStart, 1);
    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);

    await release(tester);
  });

  testWidgets('mikrofon menyala sendiri dan ucapan mengisi formulir', (
    tester,
  ) async {
    await install(tester);
    await openSheet(tester);

    // The open sheet is already in recording state.
    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
    expect(machine.kaliStart, 1);

    await say(tester, 'jajan kopi 18rb pake tunai');

    expect(find.text('Input suara'), findsNothing);
    expect(find.text('18.000'), findsOneWidget);
    expect(sourceChosen(tester, 'Tunai'), isTrue);

    await release(tester);
  });

  testWidgets('ucapan mengisi kategori, bukan hanya amount dan dompet', (
    tester,
  ) async {
    await install(tester);
    await openSheet(tester);

    // The category list has never been read on any screen before. In the past
    // the list reads empty, so "eating" doesn't find its category
    // and the Save button remains off even though the amount and wallet have been filled.
    await say(tester, 'beli makan ayam alibaba 17000 pakai tunai');

    expect(find.text('17.000'), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Simpan Transaksi'),
    );
    expect(save.onPressed, isNotNull);

    await release(tester);
  });

  testWidgets('ucapan kedua menggantikan isian ucapan pertama', (tester) async {
    await install(tester);

    await openSheet(tester);
    await say(tester, 'jajan kopi 18rb pake tunai');

    await openSheet(tester);
    await say(tester, 'beli bensin 50rb pake bank jago');

    expect(find.text('50.000'), findsOneWidget);
    expect(find.text('18.000'), findsNothing);
    expect(sourceChosen(tester, 'Bank Jago'), isTrue);
    expect(sourceChosen(tester, 'Tunai'), isFalse);

    await release(tester);
  });

  testWidgets('mikrofon kembali diam walau rekaman berakhir tanpa hasil', (
    tester,
  ) async {
    await install(tester);
    await openSheet(tester);

    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);

    machine.done();
    await tester.pumpAndSettle();

    // Without saying the sheet remains open, but the button no longer records.
    expect(find.byIcon(Icons.graphic_eq), findsNothing);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.text('Input suara'), findsOneWidget);

    await release(tester);
  });

  testWidgets('rekaman berikutnya tetap bisa dimulai', (tester) async {
    await install(tester);
    await openSheet(tester);

    machine.done();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    await say(tester, 'beli kopi 20rb pake tunai');

    expect(machine.kaliStart, 2);
    expect(find.text('20.000'), findsOneWidget);

    await release(tester);
  });

  testWidgets('galat mesin suara tampil dan tidak mengisi formulir', (
    tester,
  ) async {
    await install(tester);
    await openSheet(tester);

    machine.error('Ucapan tidak terdengar jelas. Coba ulangi lebih dekat.');
    await tester.pumpAndSettle();

    expect(
      find.text('Ucapan tidak terdengar jelas. Coba ulangi lebih dekat.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await release(tester);
  });
}
