import 'package:acisku/core/format/rupiah.dart';
import 'package:acisku/features/home/presentation/tumpukan_saldo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Deret kartu saldo: Total Saldo lalu tiap dompet, dengan titik halaman yang
/// bisa diketuk. Arah geser mendatar supaya tidak berebut dengan gulir halaman.
void main() {
  IsiKartu kartu(
    String judul, {
    int nominal = 100000,
    VoidCallback? onTap,
    Color warna = const Color(0xFF1E6B4E),
  }) => IsiKartu(
    judul: judul,
    nominal: nominal,
    warna: warna,
    ikon: 'wallet',
    onTap: onTap,
  );

  Future<void> pasang(
    WidgetTester tester, {
    VoidCallback? onTapDompet,
    bool tersembunyi = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TumpukanSaldo(
              kartu: [
                kartu(
                  'Total Saldo',
                  nominal: 250000,
                  warna: const Color(0xFF2A8462),
                ),
                kartu('Tunai', nominal: 120000, onTap: onTapDompet),
                kartu('Bank Jago', nominal: 60000),
                kartu('BRI', nominal: 70000),
              ],
              tersembunyi: tersembunyi,
              onToggleSembunyi: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double? halaman(WidgetTester tester) =>
      tester.widget<PageView>(find.byType(PageView)).controller?.page;

  testWidgets('kartu pertama Total Saldo dan jumlah titik sesuai kartu', (
    tester,
  ) async {
    await pasang(tester);

    expect(find.text('Total Saldo'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('titik-kartu-$i')), findsOneWidget);
    }
  });

  testWidgets('geser ke kiri membuka dompet pertama', (tester) async {
    await pasang(tester);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();

    expect(halaman(tester), closeTo(1, 0.01));
    expect(find.text('Tunai'), findsOneWidget);
  });

  testWidgets('mengetuk titik pindah ke kartu itu', (tester) async {
    await pasang(tester);

    await tester.tap(find.byKey(const ValueKey('titik-kartu-2')));
    await tester.pumpAndSettle();

    expect(halaman(tester), closeTo(2, 0.01));
    expect(find.text('Bank Jago'), findsOneWidget);
  });

  testWidgets('kartu dompet bisa diketuk untuk diubah', (tester) async {
    var diketuk = 0;
    await pasang(tester, onTapDompet: () => diketuk++);

    await tester.tap(find.byKey(const ValueKey('titik-kartu-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tunai'));
    await tester.pumpAndSettle();

    expect(diketuk, 1);
  });

  testWidgets('nominal disamarkan saat mode sembunyi', (tester) async {
    await pasang(tester, tersembunyi: true);

    expect(find.text('Rp••••••'), findsWidgets);
    expect(find.text(formatRupiah(250000)), findsNothing);
  });
}
