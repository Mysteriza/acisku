import 'package:acisku/core/format/format.dart';
import 'package:acisku/features/home/presentation/balance_carousel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Balance card series: Total balance for each wallet, with page dots
/// can be tapped. The direction of the slide is horizontal so you don't have to fight with the page scroll.
void main() {
  BalanceCardData card(
    String title, {
    int nominal = 100000,
    VoidCallback? onTap,
    Color warna = const Color(0xFF1E6B4E),
  }) => BalanceCardData(
    title: title,
    nominal: nominal,
    warna: warna,
    ikon: 'wallet',
    onTap: onTap,
  );

  Future<void> install(
    WidgetTester tester, {
    VoidCallback? onTapWallet,
    bool hidden = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: BalanceCarousel(
              card: [
                card(
                  'Total Saldo',
                  nominal: 250000,
                  warna: const Color(0xFF2A8462),
                ),
                card('Tunai', nominal: 120000, onTap: onTapWallet),
                card('Bank Jago', nominal: 60000),
                card('BRI', nominal: 70000),
              ],
              hidden: hidden,
              onToggleHide: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double? page(WidgetTester tester) =>
      tester.widget<PageView>(find.byType(PageView)).controller?.page;

  testWidgets('kartu pertama Total Saldo dan jumlah titik sesuai kartu', (
    tester,
  ) async {
    await install(tester);

    expect(find.text('Total Saldo'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('titik-kartu-$i')), findsOneWidget);
    }
  });

  testWidgets('geser ke kiri membuka dompet pertama', (tester) async {
    await install(tester);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();

    expect(page(tester), closeTo(1, 0.01));
    expect(find.text('Tunai'), findsOneWidget);
  });

  testWidgets('mengetuk titik pindah ke kartu itu', (tester) async {
    await install(tester);

    await tester.tap(find.byKey(const ValueKey('titik-kartu-2')));
    await tester.pumpAndSettle();

    expect(page(tester), closeTo(2, 0.01));
    expect(find.text('Bank Jago'), findsOneWidget);
  });

  testWidgets('kartu dompet bisa diketuk untuk diubah', (tester) async {
    var knocked = 0;
    await install(tester, onTapWallet: () => knocked++);

    await tester.tap(find.byKey(const ValueKey('titik-kartu-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tunai'));
    await tester.pumpAndSettle();

    expect(knocked, 1);
  });

  testWidgets('nominal disamarkan saat mode sembunyi', (tester) async {
    await install(tester, hidden: true);

    expect(find.text('Rp••••••'), findsWidgets);
    expect(find.text(formatRupiah(250000)), findsNothing);
  });
}
