import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/home/presentation/home_page.dart';
import 'package:acisku/features/reports/presentation/reports_page.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/transactions/presentation/history_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// The device font size can be up to 2× according to Android accessibility.
/// Overflow pages at that size display yellow-black lines and
/// truncating text — on the money screen, truncated text can mean nominal
/// misread.
///
/// This test runs all four main pages at three letter scales. Failure
/// The overflow shows up as a Flutter error, so there's no need for a manual check.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  const page = <String, Widget>{
    'Beranda': HomePage(),
    'Tambah Transaksi': AddTransactionPage(),
    'Riwayat': HistoryPage(),
    'Laporan': ReportsPage(),
  };

  for (final scale in [1.0, 1.5, 2.0]) {
    for (final entry in page.entries) {
      testWidgets('${entry.key} tidak meluber pada skala huruf $scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(400, 900),
                  textScaler: TextScaler.linear(scale),
                ),
                child: entry.value,
              ),
            ),
          ),
        );

        // Fixed pump count, not pumpAndSettle: Reports page loads
        // graphs, and wait for "all calm" here is not necessary.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        expect(tester.takeException(), isNull);

        // Scroll through the contents of the page: overflows often only appear in sections
        // unbuilt bottom on first view.
        final scroll = find.byType(Scrollable);
        if (scroll.evaluate().isNotEmpty) {
          await tester.drag(scroll.first, const Offset(0, -600));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 120));
          }
          expect(tester.takeException(), isNull);
        }

        // The tree is discarded before the database is closed, otherwise the stream drifts
        // still watching hanging test files.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }
  }
}
