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

  /// Aksi yang diminta dari widget, ditulis `MainActivity` saat aktivitas
  /// diluncurkan dengan URI `acisku://add`.
  static const String kunciAksi = 'w_aksi';
  static const String aksiTambah = 'tambah';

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

  /// Aksi yang sudah dibaca dari penyimpanan tetapi belum dikerjakan.
  ///
  /// Disimpan di memori supaya ketukan widget tidak hilang saat aplikasi
  /// sempat terkunci di tengah jalan: kerangka aplikasi dibuang saat kunci,
  /// lalu dibentuk ulang setelah PIN benar dan membaca aksi yang sama.
  static String? _aksiTertunda;

  /// Aksi yang menunggu dikerjakan, atau `null` bila tidak ada.
  ///
  /// Penanda di penyimpanan dihapus saat pertama kali dibaca, jadi satu
  /// ketukan hanya membuka satu formulir walau proses aplikasi ikut dimatikan.
  static Future<String?> aksiMenunggu() async {
    _aksiTertunda ??= await _bacaAksiDariPenyimpanan();
    return _aksiTertunda;
  }

  /// Menandai aksi sudah dikerjakan sehingga tidak diulang.
  static void selesaikanAksi() => _aksiTertunda = null;

  static Future<String?> _bacaAksiDariPenyimpanan() async {
    try {
      final aksi = await HomeWidget.getWidgetData<String>(kunciAksi);
      if (aksi == null || aksi.isEmpty) return null;
      await HomeWidget.saveWidgetData<String>(kunciAksi, null);
      return aksi;
    } on Object {
      return null;
    }
  }
}
