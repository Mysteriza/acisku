import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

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

/// Pembungkus `speech_to_text` dengan locale Indonesia.
///
/// Satu sesi rekam **harus** diakhiri `stop()` atau `cancel()`. Dokumentasi
/// paket menyatakan itu, termasuk untuk sesi yang berhenti sendiri karena jeda
/// habis. Tanpa penutupan, sesi berikutnya sering tidak pernah mulai sehingga
/// lembar suara terlihat "tidak merespons" pada percobaan kedua.
class SpeechService implements MesinSuara {
  SpeechService({
    SpeechToText? speech,
    this.batasDengar = const Duration(seconds: 20),
    this.jedaSelesai = const Duration(milliseconds: 1500),
  }) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  final Duration batasDengar;
  final Duration jedaSelesai;

  /// Jeda tunggu hasil akhir setelah mesin berhenti mendengarkan.
  ///
  /// Android mengirim `notListening` lebih dulu, lalu hasil akhir menyusul
  /// (plugin baru mengirim `done` setelah itu). Menutup sesi saat
  /// `notListening` membuat hasil akhirnya dibuang.
  static const Duration _tungguHasil = Duration(milliseconds: 700);

  bool _siap = false;
  bool _sesiAktif = false;
  bool _membatalkan = false;
  bool _adaHasil = false;
  Timer? _penutupTertunda;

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
      _saatGalat?.call('Mikrofon belum siap. Tutup lalu buka lagi lembar ini.');
      return;
    }

    _membatalkan = false;
    _adaHasil = false;
    _penutupTertunda?.cancel();
    _sesiAktif = true;
    try {
      await _speech.listen(
        onResult: (hasil) {
          if (hasil.recognizedWords.trim().isNotEmpty) _adaHasil = true;
          onHasil(hasil.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          localeId: 'id_ID',
          listenFor: batasDengar,
          pauseFor: jedaSelesai,
          partialResults: true,
          // Galat ditangani sendiri: `cancelOnError` akan menutup sesi sebelum
          // teks yang sudah dikenali sempat dipakai.
          cancelOnError: false,
        ),
      );
    } on Object {
      _sesiAktif = false;
      _saatGalat?.call('Rekaman tidak bisa dimulai. Coba lagi.');
    }
  }

  @override
  Future<void> berhenti() async {
    if (!_sesiAktif) return;
    try {
      // `stop` mengirim hasil akhir; status `done` menyusul dan menutup sesi.
      await _speech.stop();
    } on Object {
      await _tutupSesi();
    }
  }

  @override
  Future<void> batalkan() async {
    _membatalkan = true;
    if (!_sesiAktif) return;
    _sesiAktif = false;
    try {
      await _speech.cancel();
    } on Object {
      // Sesi sudah tidak berjalan; tidak ada yang perlu dibatalkan.
    }
  }

  void _terimaStatus(String status) {
    // `done` = seluruh hasil sudah dikirim → tutup sekarang.
    if (status == 'done') {
      _penutupTertunda?.cancel();
      unawaited(_tutupSesi());
      return;
    }
    // `notListening` hanya berarti mikrofon berhenti; hasil akhirnya menyusul.
    if (status == 'notListening') {
      _penutupTertunda?.cancel();
      _penutupTertunda = Timer(_tungguHasil, () {
        if (_sesiAktif) unawaited(_tutupSesi());
      });
    }
  }

  /// Menutup sesi sekali saja, lalu memberi tahu pemanggil.
  ///
  /// `cancel()` dipakai di sini — bukan `stop()` — karena hasil akhir sudah
  /// dikirim sebelum status `done`; memanggil `stop()` lagi hanya menambah
  /// penantian dua detik tanpa hasil baru.
  Future<void> _tutupSesi({bool beriTahu = true}) async {
    _penutupTertunda?.cancel();
    if (!_sesiAktif) return;
    _sesiAktif = false;
    final batal = _membatalkan;
    _membatalkan = false;

    try {
      await _speech.cancel();
    } on Object {
      // Bukan masalah: sesi memang sudah berakhir.
    }

    if (beriTahu && !batal) _saatSelesai?.call();
  }

  void _terimaGalat(SpeechRecognitionError galat) {
    // Android sering melaporkan `no_match`/`speech_timeout` tepat setelah
    // sebagian ucapan dikenali. Kalau sudah ada teks, teks itu yang dipakai —
    // membuangnya adalah sebab formulir tidak terisi walau pengguna bicara.
    if (_adaHasil) {
      unawaited(_tutupSesi());
      return;
    }
    unawaited(_tutupSesi(beriTahu: false));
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
    if (kode.contains('insufficient')) {
      return 'Kualitas suara kurang. Coba di tempat yang lebih tenang.';
    }
    return 'Rekaman gagal. Coba lagi.';
  }
}
