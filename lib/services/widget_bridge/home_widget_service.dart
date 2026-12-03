import 'dart:convert';

import 'package:home_widget/home_widget.dart';

import '../../core/format/format.dart';
import '../notifications/penafsir_bank.dart';

/// Jembatan data ke widget layar utama 4x2.
///
/// Hanya angka ringkasan yang dikirim, tidak pernah daftar transaksi.
class HomeWidgetService {
  static const String namaWidgetAndroid = 'AciskuWidgetProvider';

  static const String kunciTotalSaldo = 'w_total_saldo';
  static const String kunciPengeluaran = 'w_pengeluaran_hari_ini';
  static const String kunciPemasukan = 'w_pemasukan_hari_ini';

  /// Tanggal (`yyyy-MM-dd`) yang dirujuk angka masuk/keluar.
  ///
  /// Widget menggambar ulang angka tersimpan tanpa bisa membaca database
  /// terenkripsi, jadi tanpa penanda ini angka kemarin tetap tampil sebagai
  /// "hari ini" setelah tengah malam. `AciskuWidgetProvider` membandingkannya
  /// dengan tanggal perangkat dan menampilkan Rp0 bila sudah lewat hari.
  static const String kunciTanggal = 'w_tanggal';

  /// Aksi yang diminta dari widget, ditulis `MainActivity` saat aktivitas
  /// diluncurkan dengan URI `acisku://add` atau `acisku://catat-bank`.
  static const String kunciAksi = 'w_aksi';
  static const String aksiTambah = 'tambah';
  static const String aksiCatatBank = 'catatBank';

  /// Nonce instalasi pada URI aksi widget, ditulis sisi Android (`AksiWidget`).
  static const String kunciNonceAksi = 'w_nonce_aksi';

  /// Id kandidat bank yang dibawa ketukan notifikasi, ditulis `MainActivity`.
  static const String kunciAksiKandidat = 'w_aksi_kandidat';

  /// Cermin sakelar mode debugging untuk sisi Android.
  ///
  /// `LogDebug` menandai mode lewat berkas di penyimpanan aplikasi, sedangkan
  /// `NotifikasiBankService` berjalan tanpa mesin Flutter. Nilai ini yang
  /// dibacanya sebelum menulis catatan aktivitas.
  static const String kunciDebugAktif = 'w_debug';

  /// Catatan aktivitas latar belakang dari sisi Android, satu baris per event.
  static const String kunciLogBank = 'w_log_bank';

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
    await HomeWidget.saveWidgetData<String>(kunciTanggal, tanggalHariIni());
    await HomeWidget.updateWidget(androidName: namaWidgetAndroid);
    await jadwalkanPenyegaran();
  }

  /// `yyyy-MM-dd` hari ini menurut perangkat.
  ///
  /// Formatnya harus sama dengan yang dibaca sisi Kotlin; tanpa nol di depan,
  /// "2026-1-5" tidak akan cocok dengan keluaran `LocalDate`.
  static String tanggalHariIni([DateTime? sekarang]) {
    final waktu = sekarang ?? DateTime.now();
    final bulan = waktu.month.toString().padLeft(2, '0');
    final hari = waktu.day.toString().padLeft(2, '0');
    return '${waktu.year}-$bulan-$hari';
  }

  /// Menyuruh sistem menggambar ulang widget tepat setelah tengah malam.
  ///
  /// Ini API resmi plugin (`scheduleWidgetUpdates`), bukan alarm buatan
  /// sendiri: plugin yang menyiapkan alarm, menangani reboot, dan memilih mode
  /// tidak presisi bila izin alarm presisi tidak diberikan. Widget tetap
  /// menyegarkan diri tiap 30 menit lewat `updatePeriodMillis`, jadi jadwal ini
  /// hanya membuat pergantian hari terlihat tepat waktu.
  static Future<void> jadwalkanPenyegaran() async {
    final sekarang = DateTime.now();
    final tengahMalam = DateTime(
      sekarang.year,
      sekarang.month,
      sekarang.day + 1,
    );
    try {
      await HomeWidget.scheduleWidgetUpdates([
        tengahMalam,
        tengahMalam.add(const Duration(days: 1)),
      ], androidName: namaWidgetAndroid);
    } on Object {
      // Penjadwalan hanya mempercepat; angka tetap benar karena widget
      // membandingkan tanggal saat digambar ulang tiap 30 menit.
    }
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

  /// Kandidat transaksi yang menunggu dicatat, atau `null` bila tidak ada.
  ///
  /// [id] adalah penanda yang dibawa ketukan notifikasi; tanpa itu dipakai
  /// kandidat paling lama. Kandidat yang diambil dihapus dari antrean, jadi
  /// satu notifikasi hanya menghasilkan satu tawaran, sementara tawaran lain
  /// tetap tersedia.
  static Future<KandidatBank?> kandidatBankMenunggu({String? id}) async {
    try {
      final mentah = await HomeWidget.getWidgetData<String>(kunciKandidatBank);
      if (mentah == null || mentah.isEmpty) return null;

      final pilihan = ambilKandidatBank(mentah, id: id);
      if (pilihan == null) return null;

      await HomeWidget.saveWidgetData<String>(
        kunciKandidatBank,
        pilihan.sisa.isEmpty ? null : pilihan.sisa,
      );
      return KandidatBank.dariJson(pilihan.isi);
    } on Object {
      return null;
    }
  }

  /// Dipakai saat aplikasi dibuka dari tombol pada widget.
  static Future<Uri?> peluncuranAwal() =>
      HomeWidget.initiallyLaunchedFromHomeWidget();

  /// Ketukan pada widget saat aplikasi sudah berjalan.
  static Stream<Uri?> get ketukan => HomeWidget.widgetClicked;

  /// Mengikuti sakelar mode debugging supaya sisi Android tahu harus mencatat.
  static Future<void> setDebugAktif(bool nilai) =>
      HomeWidget.saveWidgetData<String>(kunciDebugAktif, nilai ? '1' : '0');

  /// Mengambil catatan aktivitas Android lalu mengosongkannya.
  ///
  /// Hanya berisi label bank dan hasil tafsir, tanpa nominal atau isi pesan.
  static Future<List<String>> ambilLogBank() async {
    try {
      final mentah = await HomeWidget.getWidgetData<String>(kunciLogBank);
      if (mentah == null || mentah.isEmpty) return const [];
      await HomeWidget.saveWidgetData<String>(kunciLogBank, null);
      return mentah
          .split('\n')
          .where((baris) => baris.trim().isNotEmpty)
          .toList();
    } on Object {
      return const [];
    }
  }

  /// Nonce instalasi, atau `null` bila widget belum pernah digambar.
  static Future<String?> nonceAksi() async {
    try {
      final nilai = await HomeWidget.getWidgetData<String>(kunciNonceAksi);
      if (nilai == null || nilai.isEmpty) return null;
      return nilai;
    } on Object {
      return null;
    }
  }

  /// Aksi yang sudah dibaca dari penyimpanan tetapi belum dikerjakan.
  ///
  /// Disimpan di memori supaya ketukan widget tidak hilang saat aplikasi
  /// sempat terkunci di tengah jalan: kerangka aplikasi dibuang saat kunci,
  /// lalu dibentuk ulang setelah PIN benar dan membaca aksi yang sama.
  static String? _aksiTertunda;

  /// Id kandidat bank yang ikut pada aksi terakhir, lalu dikosongkan.
  static Future<String?> kandidatMenungguId() async {
    try {
      final id = await HomeWidget.getWidgetData<String>(kunciAksiKandidat);
      if (id == null || id.isEmpty) return null;
      await HomeWidget.saveWidgetData<String>(kunciAksiKandidat, null);
      return id;
    } on Object {
      return null;
    }
  }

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

/// `true` bila [uri] datang dari PendingIntent widget milik instalasi ini.
///
/// `MainActivity` diekspor, jadi aplikasi lain bisa mengirim `acisku://add`
/// atau `acisku://catat-bank` dengan action yang dibaca plugin `home_widget`.
/// Sisi Android sudah menolak URI tanpa nonce untuk kanal `w_aksi`; kanal
/// navigasi ini memakai aturan yang sama supaya tidak ada pintu kedua.
bool aksiWidgetSah(Uri? uri, String? nonce) {
  if (uri == null || nonce == null || nonce.isEmpty) return false;
  if (uri.scheme != 'acisku') return false;
  return uri.queryParameters['n'] == nonce;
}

/// Memilih satu kandidat bank dari [mentah] dan mengembalikan sisanya.
///
/// [mentah] adalah JSON array yang ditulis `NotifikasiBankService`; format lama
/// (satu objek tanpa id) tetap diterima. Mengembalikan `null` bila tidak ada
/// kandidat yang cocok. Dipisah dari plugin supaya antrean bisa diuji.
({String isi, String sisa})? ambilKandidatBank(String mentah, {String? id}) {
  try {
    final data = jsonDecode(mentah);
    if (data is Map) {
      return id == null ? (isi: jsonEncode(data), sisa: '') : null;
    }
    if (data is! List) return null;

    final daftar = [
      for (final entri in data)
        if (entri is Map) Map<String, dynamic>.from(entri),
    ];
    if (daftar.isEmpty) return null;

    var indeks = 0;
    if (id != null) {
      indeks = daftar.indexWhere((entri) => entri['id'] == id);
      if (indeks < 0) return null;
    }

    final dipilih = daftar.removeAt(indeks);
    return (isi: jsonEncode(dipilih), sisa: jsonEncode(daftar));
  } on FormatException {
    return null;
  }
}
