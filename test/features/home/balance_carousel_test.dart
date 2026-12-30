import 'package:acisku/core/format/format.dart';
import 'package:acisku/features/home/presentation/balance_carousel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Balance card series: Total balance for each wallet, with page dots
/// can be tapped. The direction of the slide is horizontal so you don't have to fight with the page scroll.
void main() {
  BalanceCardData card(
    String title, {
    int amount = 100000,
    VoidCallback? onTap,
    Color color = const Color(0xFF1E6B4E),
  }) => BalanceCardData(
    title: title,
    amount: amount,
    color: color,
    icon: 'wallet',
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
                  amount: 250000,
                  color: const Color(0xFF2A8462),
                ),
                card('Tunai', amount: 120000, onTap: onTapWallet),
                card('Bank Jago', amount: 60000),
                card('BRI', amount: 70000),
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

  testWidgets('amount disamarkan saat mode sembunyi', (tester) async {
    await install(tester, hidden: true);

    final visible = find.text(formatRupiah(250000));
    expect(visible, findsOneWidget);
    final visibleOpacity = tester.widget<AnimatedOpacity>(
      find.ancestor(of: visible, matching: find.byType(AnimatedOpacity)).first,
    );
    expect(visibleOpacity.opacity, 0);
    final masked = find.text('Rp••••••').first;
    final maskedOpacity = tester.widget<AnimatedOpacity>(
      find.ancestor(of: masked, matching: find.byType(AnimatedOpacity)).first,
    );
    expect(maskedOpacity.opacity, 1);
  });

  testWidgets('posisi Rp dan ukuran font tidak berubah saat show/hide', (
    tester,
  ) async {
    var hidden = false;
    late StateSetter rebuild;
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return BalanceCarousel(
                  card: [
                    BalanceCardData(
                      title: 'Total Saldo',
                      amount: 3144447,
                      color: const Color(0xFF2E8468),
                      icon: 'wallet',
                      description: 'Dompet + tabungan',
                      detailLeft: 'Masuk Rp0',
                      detailRight: 'Keluar Rp20.701',
                      highlightDetail: true,
                    ),
                  ],
                  hidden: hidden,
                  onToggleHide: () => rebuild(() => hidden = !hidden),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final amountVisible = find.text(formatRupiah(3144447));
    final leftVisible = find.text('Masuk Rp0');
    final rightVisible = find.text('Keluar Rp20.701');
    final amountShown = tester.getRect(amountVisible);
    final leftShown = tester.getRect(leftVisible);
    final rightShown = tester.getRect(rightVisible);

    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pumpAndSettle();

    final amountHidden = tester.getRect(amountVisible);
    final leftHidden = tester.getRect(leftVisible);
    final rightHidden = tester.getRect(rightVisible);
    expect(amountHidden.topLeft, amountShown.topLeft);
    expect(amountHidden.size, amountShown.size);
    expect(leftHidden.topLeft, leftShown.topLeft);
    expect(leftHidden.size, leftShown.size);
    expect(rightHidden.topLeft, rightShown.topLeft);
    expect(rightHidden.size, rightShown.size);

    final maskedAmount = tester.getRect(find.text('Rp••••••'));
    expect(maskedAmount.topLeft, amountShown.topLeft);
    expect(maskedAmount.height, amountShown.height);
  });
}
