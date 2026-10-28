import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/debug/log_debug.dart';

/// Antarmuka mesin suara.
///
/// Dipisah dari [SpeechService] supaya lembar suara bisa diuji tanpa mikrofon,
/// sama seperti `PenyimpananToken` memisahkan penyimpanan aman dari jaringan.
abstract class MesinSuara {
  /// Menyiapkan mesin dan memasang pendengar.
  ///
  /// [saatSelesai] dipanggil sekali setiap sesi rekam berakhir — baik karena
  /// pengguna diam, batas waktu tercapai, maupun karena dihentikan. [saatGalat]
  /// menerima pesan siap-tampil bila sesi gagal.
  Future<bool> siapkan({
    required void Function() saatSelesai,
    void Function(String pesan)? saatGalat,
  });

  /// Mulai satu sesi rekam. Future-nya selesai setelah mesin menerima perintah,
  /// bukan setelah rekaman berakhir.
  Future<void> mulai(void Function(String) onHasil);

  /// Menghentikan sesi dan menunggu hasil akhirnya.
  Future<void> berhenti();

  /// Membuang sesi berjalan tanpa hasil. Wajib dipanggil saat lembar ditutup.
  Future<void> batalkan();
}

/// Pembungkus `speech_to_text` dengan bahasa Indonesia.
///
/// Urutan dari plugin Android: `notListening` → hasil akhir → `done`. Jadi sesi
/// tidak boleh ditutup saat `notListening`, dan `cancel()` tidak boleh dipakai
/// untuk menutup — ia membuang hasil akhir sekaligus memutus sambungan pengenal.
class SpeechService implements MesinSuara {
  SpeechService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;

  /// Bahasa pengenalan yang diminta ke mesin suara.
  ///
  /// Dipatok, jangan diganti hasil `locales()`: di Android 13+ daftar itu hanya
  /// memuat bahasa *on-device* dan cadangannya menyasar paket yang bukan
  /// pengenal di HP Samsung, sehingga isinya bahasa sistem saja dan ucapan
  /// Indonesia dikenali sebagai Inggris (§4.29).
  static const String bahasa = 'id_ID';

  /// Nama bahasa untuk ditampilkan ke pengguna.
  static const String labelBahasa = 'Indonesia';

  /// Batas satu sesi rekam, dan jeda diam yang menutupnya lebih awal.
  static const Duration batasDengar = Duration(seconds: 30);
  static const Duration jedaSelesai = Duration(seconds: 3);

  /// Batas menunggu hasil akhir setelah mesin berhenti mendengarkan.
  ///
  /// Lewat dari ini, ucapan terakhir yang sudah dikenali yang dipakai.
  static const Duration tungguHasilAkhir = Duration(milliseconds: 1200);

  bool _siap = false;
  bool _sesiAktif = false;
  bool _membatalkan = false;
  bool _mendengar = false;
  bool _akhirDiterima = false;

  /// Ucapan terakhir yang dikenali pada sesi berjalan.
  String _teksTerakhir = '';

  Timer? _penutup;

  void Function()? _saatSelesai;
  void Function(String pesan)? _saatGalat;

  @override
  Future<bool> siapkan({
    required void Function() saatSelesai,
    void Function(String pesan)? saatGalat,
  }) async {
    _saatSelesai = saatSelesai;
    _saatGalat = saatGalat;
    if (_siap) return true;

    try {
      _siap = await _speech.initialize(
        onStatus: _terimaStatus,
        onError: _terimaGalat,
      );
    } on Object {
      _siap = false;
    }
    return _siap;
  }

  @override
  Future<void> mulai(void Function(String) onHasil) async {
    if (!_siap) {
      // Sekali coba siapkan ulang: percobaan pertama bisa gagal karena mesin
      // suara belum selesai menyiapkan dirinya.
      final berhasil = await siapkan(
        saatSelesai: _saatSelesai ?? () {},
        saatGalat: _saatGalat,
      );
      if (!berhasil) {
        _saatGalat?.call(
          'Mikrofon tidak bisa dipakai. Periksa izin mikrofon aplikasi ini.',
        );
        return;
      }
    }

    _membatalkan = false;
    _teksTerakhir = '';
    _akhirDiterima = false;

    if (await _dengar(onHasil)) return;

    // Mesin menolak tanpa mengirim status apa pun — biasanya karena sesi
    // sebelumnya belum benar-benar tertutup. Bersihkan lalu coba sekali lagi;
    // tanpa ini lembar suara diam saja dan pengguna tidak tahu apa-apa.
    LogDebug.instance.peringatan(
      'Input suara: mesin menolak mulai, sesi dibersihkan lalu diulang.',
    );
    await _paksaTutup();
    await Future<void>.delayed(const Duration(milliseconds: 120));

    if (await _dengar(onHasil)) return;

    _sesiAktif = false;
    LogDebug.instance.galat('Input suara: mikrofon tidak mau menyala.');
    _saatGalat?.call(
      'Mikrofon masih dipakai aplikasi lain. Tutup aplikasi itu, lalu coba '
      'lagi.',
    );
  }

  /// Satu percobaan menyalakan mikrofon.
  ///
  /// `false` berarti mesin diam saja (tanpa status `listening`), jadi perlu diulang.
  Future<bool> _dengar(void Function(String) onHasil) async {
    _mendengar = false;
    _sesiAktif = true;
    try {
      await _speech.listen(
        onResult: (hasil) => _terimaHasil(hasil, onHasil),
        listenOptions: SpeechListenOptions(
          localeId: bahasa,
          listenFor: batasDengar,
          pauseFor: jedaSelesai,
          partialResults: true,
        ),
      );
    } on Object catch (galat) {
      _sesiAktif = false;
      LogDebug.instance.galat('Input suara: listen ditolak', galat);
      _saatGalat?.call('Rekaman tidak bisa dimulai. Coba lagi.');
      return true;
    }

    // Status `listening` dikirim plugin sebelum perintah `listen` selesai. Bila
    // belum terlihat, beri jeda satu frame dulu sebelum menyimpulkan bahwa
    // mikrofon menolak — jangan membuang sesi yang sebenarnya berjalan.
    if (!_mendengar) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    if (!_mendengar) {
      _sesiAktif = false;
      return false;
    }
    LogDebug.instance.info('Input suara: mikrofon menyala.');
    return true;
  }

  void _terimaHasil(
    SpeechRecognitionResult hasil,
    void Function(String) onHasil,
  ) {
    final teks = hasil.recognizedWords.trim();
    if (teks.isNotEmpty) {
      _teksTerakhir = teks;
      onHasil(teks);
    }
    if (hasil.finalResult) {
      _akhirDiterima = true;
      // Hasil akhir adalah tanda paling kuat bahwa ucapan sudah lengkap: tutup
      // sekarang, supaya formulir terisi tanpa menunggu jeda diam.
      unawaited(_selesaikan());
    }
  }

  @override
  Future<void> berhenti() async {
    if (!_sesiAktif) return;
    try {
      // `stop` meminta hasil akhir; status `done` menyusul dan menutup sesi.
      await _speech.stop();
    } on Object {
      await _selesaikan();
      return;
    }
    // Kalau mesin tidak melapor apa pun, jangan biarkan tombol menyala terus.
    _jadwalkanTutup();
  }

  @override
  Future<void> batalkan() async {
    _membatalkan = true;
    if (!_sesiAktif) return;
    await _paksaTutup();
  }

  void _terimaStatus(String status) {
    final mendengar = status == 'listening';
    if (_mendengar != mendengar) {
      _mendengar = mendengar;
      LogDebug.instance.info('Input suara: status $status.');
    }

    if (status == 'done') {
      // Hasil akhir sudah diterima → tutup seketika. Kalau belum, beri waktu
      // sebentar: Android mengirim `done` sebelum hasil akhirnya sampai.
      if (_akhirDiterima) {
        unawaited(_selesaikan());
      } else {
        _jadwalkanTutup();
      }
      return;
    }
    if (status == 'notListening') {
      _jadwalkanTutup();
    }
  }

  /// Menutup sesi setelah hasil akhir tidak kunjung datang.
  void _jadwalkanTutup() {
    if (!_sesiAktif || _penutup != null) return;
    _penutup = Timer(tungguHasilAkhir, () => unawaited(_selesaikan()));
  }

  /// Menutup sesi sekali saja, lalu memberi tahu pemanggil.
  ///
  /// Memakai `stop`, bukan `cancel`: `cancel` membuang hasil akhir dan memutus
  /// sambungan pengenal sehingga sesi berikutnya menunggu sambungan baru.
  Future<void> _selesaikan() async {
    _penutup?.cancel();
    _penutup = null;
    if (!_sesiAktif) return;
    _sesiAktif = false;

    final batal = _membatalkan;
    _membatalkan = false;

    if (_speech.isListening) {
      try {
        await _speech.stop();
      } on Object {
        // Sesi memang sudah berakhir; tidak ada yang perlu ditutup.
      }
    }

    if (batal) return;
    LogDebug.instance.info(
      'Input suara: sesi ditutup, ${_teksTerakhir.length} karakter dikenali.',
    );
    _saatSelesai?.call();
  }

  /// Membuang sesi berjalan tanpa memedulikan hasilnya.
  Future<void> _paksaTutup() async {
    _penutup?.cancel();
    _penutup = null;
    _sesiAktif = false;
    try {
      await _speech.cancel();
    } on Object {
      // Sesi sudah tidak berjalan; tidak ada yang perlu dibatalkan.
    }
  }

  void _terimaGalat(SpeechRecognitionError galat) {
    final adaTeks = _teksTerakhir.isNotEmpty;
    unawaited(_selesaikan());
    if (adaTeks) {
      // Ucapan yang sudah dikenali lebih berharga daripada kode galatnya.
      LogDebug.instance.info(
        'Input suara: galat ${galat.errorMsg} diabaikan, ucapan sudah terbaca.',
      );
      return;
    }
    LogDebug.instance.peringatan('Input suara: galat ${galat.errorMsg}.');
    _saatGalat?.call(_pesanGalat(galat));
  }

  /// Pesan berbahasa Indonesia untuk galat mesin suara.
  ///
  /// Kode galat Android dipetakan ke kalimat yang bisa ditindaklanjuti; kode
  /// yang tidak dikenal tetap mendapat pesan umum, bukan teks teknis.
  static String _pesanGalat(SpeechRecognitionError galat) {
    final kode = galat.errorMsg.toLowerCase();
    if (kode.contains('network')) {
      return 'Perekam suara butuh koneksi untuk mengenali ucapan.';
    }
    if (kode.contains('permission') || kode.contains('not_allowed')) {
      return 'Izin mikrofon belum diberikan. Aktifkan di Pengaturan.';
    }
    if (kode.contains('busy')) {
      return 'Mikrofon masih dipakai. Tunggu sebentar lalu coba lagi.';
    }
    if (kode.contains('no_match') || kode.contains('speech_timeout')) {
      return 'Ucapan tidak terdengar jelas. Coba ulangi lebih dekat.';
    }
    if (kode.contains('language')) {
      return 'Bahasa Indonesia belum terpasang di pengenalan suara HP. '
          'Unduh paket bahasanya lewat tombol pengaturan di atas.';
    }
    return 'Rekaman gagal. Coba lagi.';
  }
}
