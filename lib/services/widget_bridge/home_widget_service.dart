import 'package:home_widget/home_widget.dart';

import '../../core/format/rupiah.dart';
import '../notifications/penafsir_bank.dart';

/// Jembatan data ke widget layar utama 4x2.
///
/// Hanya angka ringkasan yang dikirim, tidak pernah daftar transaksi.
class HomeWidgetService {
  static const String namaWidgetAndroid = 'AciskuWidgetProvider';

  static const String kunciTotalSaldo = 'w_total_saldo';
  static const String kunciPengeluaran = 'w_pengeluaran_hari_ini';
  static const String kunciPemasukan = 'w_pemasukan_hari_ini';

  /// Aksi yang diminta dari widget, ditulis `MainActivity` saat aktivitas
  /// diluncurkan dengan URI `acisku://add` atau `acisku://catat-bank`.
  static const String kunciAksi = 'w_aksi';
  static const String aksiTambah = 'tambah';
  static const String aksiCatatBank = 'catatBank';

  /// Dibaca `NotifikasiBankService` (Kotlin) sebelum memproses notifikasi.
  /// Disimpan di penyimpanan yang sama supaya satu sakelar cukup.
  static const String kunciBacaBank = 'w_baca_bank';
  static const String kunciKandidatBank = 'w_kandidat_bank';

  static Future<void> siapkan() async {
    await HomeWidget.setAppGroupId('group.com.acisku.acisku');
  }

  static Future<void> sinkronkan({
    required int totalSaldo,
    required int pengeluaranHariIni,
    required int pemasukanHariIni,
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
    await HomeWidget.updateWidget(androidName: namaWidgetAndroid);
  }

  // ── Deteksi transaksi bank ────────────────────────────────

  /// Menyalakan atau mematikan pembacaan notifikasi bank.
  ///
  /// Nilainya dibaca sisi Kotlin pada setiap notifikasi masuk, jadi efeknya
  /// langsung tanpa perlu membuka ulang aplikasi.
  static Future<void> setBacaBank(bool nilai) =>
      HomeWidget.saveWidgetData<String>(kunciBacaBank, nilai ? '1' : '0');

  static Future<bool> bacaBankAktif() async =>
      await HomeWidget.getWidgetData<String>(kunciBacaBank) == '1';

  /// Disimpan di memori supaya tawaran tidak hilang saat aplikasi sempat
  /// terkunci di tengah jalan: kerangka aplikasi dibuang saat kunci, lalu
  /// dibentuk ulang setelah PIN benar.
  static String? _kandidatTertunda;

  /// Kandidat transaksi yang menunggu dicatat, atau `null` bila tidak ada.
  ///
  /// Nilainya dihapus dari penyimpanan saat pertama kali dibaca, jadi satu
  /// notifikasi hanya menghasilkan satu tawaran.
  static Future<KandidatBank?> kandidatBankMenunggu() async {
    _kandidatTertunda ??= await _bacaKandidatDariPenyimpanan();
    final mentah = _kandidatTertunda;
    if (mentah == null) return null;
    return KandidatBank.dariJson(mentah);
  }

  /// Menandai kandidat sudah dipakai sehingga tidak ditawarkan lagi.
  static void selesaikanKandidatBank() => _kandidatTertunda = null;

  static Future<String?> _bacaKandidatDariPenyimpanan() async {
    try {
      final mentah = await HomeWidget.getWidgetData<String>(kunciKandidatBank);
      if (mentah == null || mentah.isEmpty) return null;
      // Teks notifikasi bank tidak dibiarkan menetap di penyimpanan.
      await HomeWidget.saveWidgetData<String>(kunciKandidatBank, null);
      return mentah;
    } on Object {
      return null;
    }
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
