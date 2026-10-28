import 'package:acisku/core/format/rupiah.dart';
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
    VoidCallback? onTap,
    Color warna = const Color(0xFF1E6B4E),
  }) => IsiKartu(
    judul: judul,
    nominal: nominal,
    warna: warna,
    ikon: 'wallet',
    posisi: posisi,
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
                onTap: onTapDompet,
              ),
              kartu('Bank Jago', nominal: 60000, posisi: '2/3'),
              kartu('BRI', nominal: 70000, posisi: '3/3'),
            ],
            tersembunyi: false,
            onToggleSembunyi: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nominal kartu belakang rata kanan, sepanjang apa pun digitnya', (
    tester,
  ) async {
    /// Tepi kanan teks nominal pada kartu yang mengintip di belakang.
    Future<double> tepiKanan(int nominal) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TumpukanSaldo(
              kartu: [
                kartu('Total Saldo', nominal: 250000),
                kartu('Tunai', nominal: nominal),
              ],
              tersembunyi: false,
              onToggleSembunyi: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getTopRight(find.text(formatRupiah(nominal))).dx;
    }

    final pendek = await tepiKanan(1000);
    final panjang = await tepiKanan(987654321);

    // Dulu angka pendek berhenti di tengah karena kotaknya ikut melebar
    // mengikuti ruang yang tersedia, bukan mengikuti panjang teks.
    expect(panjang, closeTo(pendek, 0.5));
  });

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

  testWidgets('swipe ke bawah tidak mengganti kartu yang mengintip', (
    tester,
  ) async {
    await pasang(tester);

    // Di belakang Total Saldo mengintip Tunai, dan Bank Jago di belakangnya.
    expect(find.text('Tunai'), findsOneWidget);
    expect(find.text('Bank Jago'), findsOneWidget);

    final gestur = await tester.startGesture(
      tester.getCenter(find.byType(TumpukanSaldo)),
    );
    await gestur.moveBy(const Offset(0, 40));
    await tester.pump();

    // Kartu sebelumnya (BRI, karena daftar berputar) tampil penuh di slot
    // depan, tepat di bawah kartu yang sedang ditarik turun.
    expect(find.text('BRI'), findsOneWidget);
    // Kartu yang mengintip harus tetap Tunai. Bila ia hilang dan diganti BRI
    // di slot yang sama, tumpukan tampak melompat ke kartu lain.
    expect(find.text('Tunai'), findsOneWidget);

    await gestur.up();
    await tester.pumpAndSettle();
  });

  testWidgets('swipe ke bawah kembali ke kartu sebelumnya', (tester) async {
    await pasang(tester);

    await tester.drag(find.byType(TumpukanSaldo), const Offset(0, 320));
    await tester.pumpAndSettle();

    // Total Saldo kartu pertama, jadi kartu sebelumnya adalah yang terakhir.
    expect(find.text('3/3'), findsOneWidget);
    expect(find.text('Total Saldo'), findsWidgets);
  });

  testWidgets('tumpukan pendek tidak menggambar kartu yang sama dua kali', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TumpukanSaldo(
            kartu: [
              kartu('Total Saldo', nominal: 250000),
              kartu('Tunai', nominal: 120000),
              kartu('BRI', nominal: 70000),
            ],
            tersembunyi: false,
            onToggleSembunyi: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gestur = await tester.startGesture(
      tester.getCenter(find.byType(TumpukanSaldo)),
    );
    await gestur.moveBy(const Offset(0, 40));
    await tester.pump();

    // BRI kartu sebelumnya sekaligus kartu paling belakang: ia hanya boleh
    // tampil sekali, yaitu di slot depan.
    expect(find.text('BRI'), findsOneWidget);
    expect(find.text('Tunai'), findsOneWidget);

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
