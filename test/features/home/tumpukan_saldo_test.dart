import 'package:acisku/features/home/presentation/tumpukan_saldo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Penanda posisi hanya milik kartu dompet, dan jumlahnya mengikuti jumlah
/// dompet — bukan jumlah kartu (Total Saldo tidak ikut dihitung).
void main() {
  IsiKartu kartu(
    String judul, {
    String? posisi,
    int nominal = 100000,
    bool bisaTransfer = false,
    VoidCallback? onTap,
    Color warna = const Color(0xFF1E6B4E),
  }) => IsiKartu(
    judul: judul,
    nominal: nominal,
    warna: warna,
    ikon: 'wallet',
    posisi: posisi,
    bisaTransfer: bisaTransfer,
    onTap: onTap,
  );

  Future<void> pasang(WidgetTester tester, {VoidCallback? onTapDompet}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TumpukanSaldo(
            kartu: [
              kartu(
                'Total Saldo',
                nominal: 250000,
                warna: const Color(0xFF2A8462),
              ),
              kartu(
                'Tunai',
                nominal: 120000,
                posisi: '1/3',
                bisaTransfer: true,
                onTap: onTapDompet,
              ),
              kartu(
                'Bank Jago',
                nominal: 60000,
                posisi: '2/3',
                bisaTransfer: true,
              ),
              kartu('BRI', nominal: 70000, posisi: '3/3', bisaTransfer: true),
            ],
            tersembunyi: false,
            onToggleSembunyi: () {},
            onTransfer: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('kartu total tidak menampilkan posisi', (tester) async {
    await pasang(tester);

    expect(find.text('Total Saldo'), findsOneWidget);
    // Empat kartu (total + 3 dompet) tidak boleh menghasilkan penanda "1/4".
    expect(find.text('1/4'), findsNothing);
    expect(find.text('1/3'), findsNothing);
  });

  testWidgets('kartu dompet pertama menampilkan 1/3', (tester) async {
    await pasang(tester);

    await tester.drag(find.byType(TumpukanSaldo), const Offset(0, -320));
    await tester.pumpAndSettle();

    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('1/4'), findsNothing);
  });

  testWidgets('kartu yang masuk tampil penuh saat swipe berjalan', (
    tester,
  ) async {
    await pasang(tester);

    double ukuranNominal() =>
        tester.widget<Text>(find.text('Rp120.000').first).style!.fontSize!;

    // Sebelum digeser, nominal kartu berikutnya hanya tampil kecil di strip.
    final kecil = ukuranNominal();

    final gestur = await tester.startGesture(
      tester.getCenter(find.byType(TumpukanSaldo)),
    );
    await gestur.moveBy(const Offset(0, -60));
    await tester.pump();

    // Di tengah swipe kartunya sudah berisi, dan nominalnya ikut membesar
    // sambil bergerak masuk — bukan kotak kosong.
    expect(ukuranNominal(), greaterThan(kecil));
    expect(find.text('Tunai'), findsWidgets);

    await gestur.up();
    await tester.pumpAndSettle();
  });

  testWidgets('kartu dompet bisa diketuk untuk diubah', (tester) async {
    var diketuk = 0;
    await pasang(tester, onTapDompet: () => diketuk++);

    // Kartu Total Saldo tidak punya aksi; pindah dulu ke kartu dompet.
    await tester.drag(find.byType(TumpukanSaldo), const Offset(0, -320));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tunai').first);
    await tester.pumpAndSettle();

    expect(diketuk, 1);
  });
}
