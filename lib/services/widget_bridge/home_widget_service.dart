import 'package:home_widget/home_widget.dart';

import '../../core/format/rupiah.dart';
import '../../core/format/tanggal.dart';

/// Jembatan data ke widget layar utama 4x2.
///
/// Hanya angka ringkasan yang dikirim, tidak pernah daftar transaksi.
class HomeWidgetService {
  static const String namaWidgetAndroid = 'AciskuWidgetProvider';

  static const String kunciTotalSaldo = 'w_total_saldo';
  static const String kunciPengeluaran = 'w_pengeluaran_hari_ini';
  static const String kunciPemasukan = 'w_pemasukan_hari_ini';
  static const String kunciDiperbarui = 'w_diperbarui';

  static Future<void> siapkan() async {
    await HomeWidget.setAppGroupId('group.com.acisku.acisku');
  }

  static Future<void> sinkronkan({
    required int totalSaldo,
    required int pengeluaranHariIni,
    required int pemasukanHariIni,
    DateTime? waktu,
  }) async {
    await HomeWidget.saveWidgetData<String>(
      kunciTotalSaldo,
      formatRupiah(totalSaldo),
    );
    await HomeWidget.saveWidgetData<String>(
      kunciPengeluaran,
      formatRupiah(pengeluaranHariIni),
    );
    await HomeWidget.saveWidgetData<String>(
      kunciPemasukan,
      formatRupiah(pemasukanHariIni),
    );
    await HomeWidget.saveWidgetData<String>(
      kunciDiperbarui,
      'Diperbarui ${formatJam(waktu ?? DateTime.now())}',
    );
    await HomeWidget.updateWidget(androidName: namaWidgetAndroid);
  }

  /// Dipakai saat aplikasi dibuka dari tombol pada widget.
  static Future<Uri?> peluncuranAwal() =>
      HomeWidget.initiallyLaunchedFromHomeWidget();

  /// Ketukan pada widget saat aplikasi sudah berjalan.
  static Stream<Uri?> get ketukan => HomeWidget.widgetClicked;
}
