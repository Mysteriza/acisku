import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/format/tanggal.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/features/home/presentation/home_page.dart';
import 'package:acisku/features/reports/presentation/reports_page.dart';
import 'package:acisku/features/transactions/presentation/add_transaction_page.dart';
import 'package:acisku/features/transactions/presentation/history_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Ukuran huruf perangkat bisa mencapai 2× menurut aksesibilitas Android.
/// Halaman yang meluber pada ukuran itu menampilkan garis kuning-hitam dan
/// memotong teks — di layar uang, teks yang terpotong bisa berarti nominal
/// yang salah dibaca.
///
/// Uji ini menjalankan keempat halaman utama pada tiga skala huruf. Kegagalan
/// luberan muncul sebagai galat Flutter, jadi tidak perlu pemeriksaan manual.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting(kLocaleId));
  setUp(() => db = AppDatabase.memori());
  tearDown(() => db.close());

  const halaman = <String, Widget>{
    'Beranda': HomePage(),
    'Tambah Transaksi': AddTransactionPage(),
    'Riwayat': HistoryPage(),
    'Laporan': ReportsPage(),
  };

  for (final skala in [1.0, 1.5, 2.0]) {
    for (final entry in halaman.entries) {
      testWidgets('${entry.key} tidak meluber pada skala huruf $skala', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(400, 900),
                  textScaler: TextScaler.linear(skala),
                ),
                child: entry.value,
              ),
            ),
          ),
        );

        // Jumlah pump tetap, bukan pumpAndSettle: halaman Laporan memuat
        // grafik, dan menunggu "semua tenang" di sini tidak perlu.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        expect(tester.takeException(), isNull);

        // Gulir seluruh isi halaman: luberan sering hanya muncul di bagian
        // bawah yang belum dibangun pada tampilan pertama.
        final gulir = find.byType(Scrollable);
        if (gulir.evaluate().isNotEmpty) {
          await tester.drag(gulir.first, const Offset(0, -600));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 120));
          }
          expect(tester.takeException(), isNull);
        }

        // Pohon dibuang sebelum database ditutup, kalau tidak stream drift yang
        // masih ditonton menggantungkan berkas uji.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }
  }
}
