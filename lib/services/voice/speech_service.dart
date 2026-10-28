import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/debug/log_debug.dart';

/// Antarmuka mesin suara, supaya lembar suara bisa diuji tanpa mikrofon.
abstract class MesinSuara {
  /// Menyiapkan mesin dan memasang pendengar.
  Future<bool> siapkan({
    required void Function() saatSelesai,
    void Function(String pesan)? saatGalat,
  });

  /// Mulai satu sesi rekam.
  Future<void> mulai(void Function(String) onHasil);

  /// Hentikan sesi lebih awal dan pakai hasil akhirnya.
  Future<void> berhenti();

  /// Buang sesi berjalan. Wajib saat lembar ditutup.
  Future<void> batalkan();
}

/// Pembungkus `speech_to_text` berbahasa Indonesia.
///
/// Pelajaran dari sumber plugin Android yang menentukan bentuk kelas ini:
///
/// - `startListening` **menolak diam-diam** (`result.success(false)`, tanpa galat
///   dan tanpa status) bila flag `listening` di sisi native masih `true`. Flag
///   itu hanya dikirim ulang bila berbeda, jadi sesi baru bisa tidak pernah
///   diberi status `listening`.
/// - Satu-satunya cara membersihkan flag itu adalah `stop()`/`cancel()`.
///   Karena itu setiap awal sesi didahului `cancel()` yang murah dan idempoten.
/// - `cancel()` membuang hasil akhir dan memutus sambungan pengenal, jadi
///   penutupan sesi normal memakai `stop()`.
class SpeechService implements MesinSuara {
  SpeechService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  /// Satu mesin untuk seluruh aplikasi: `initialize()` cukup sekali, dan status
  /// dari plugin tidak berpindah pemilik saat lembar dibuka ulang.
  static final SpeechService bersama = SpeechService();

  final SpeechToText _speech;

  /// Dipatok, jangan diambil dari `locales()`: di Android 13+ daftar itu hanya
  /// memuat bahasa on-device dan cadangannya menyasar paket yang bukan pengenal
  /// di HP Samsung, sehingga ucapan Indonesia dikenali sebagai Inggris.
  static const String bahasa = 'id_ID';
  static const String labelBahasa = 'Indonesia';

  /// Batas satu sesi rekam.
  static const Duration batasDengar = Duration(seconds: 30);

  /// Jeda diam yang menutup sesi — permintaan pemilik: 2 detik.
  static const Duration _jedaSelesai = Duration(seconds: 2);

  /// Batas menunggu hasil akhir sesudah pengenal berhenti mendengarkan.
  static const Duration tungguHasilAkhir = Duration(milliseconds: 600);

  /// Batas menunggu tanda kehidupan pertama setelah `listen`.
  static const Duration _tungguMulai = Duration(milliseconds: 900);

  /// Jeda agar pengenal native benar-benar melepas mikrofon.
  static const Duration _jedaRilis = Duration(milliseconds: 200);

  /// Satu-satunya teks untuk "mesin suara tidak bisa dipakai", dipakai lembar
  /// suara maupun jalur `mulai` supaya tidak ada dua kalimat berbeda.
  static const String pesanTidakSiap =
      'Pengenalan suara HP tidak aktif. Buka Setelan → Bahasa & masukan → '
      'Input suara, aktifkan layanannya, lalu buka lembar ini lagi.';

  bool _siap = false;
  bool _sesiAktif = false;
  bool _membatalkan = false;
  bool _mendengar = false;
  bool _akhirDiterima = false;
  bool _sedangBerhenti = false;
  String _teksTerakhir = '';

  Timer? _penutup;
  Completer<bool>? _kabar;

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
    return _inisialisasi();
  }

  Future<bool> _inisialisasi() async {
    try {
      _siap = await _speech.initialize(
        onStatus: _terimaStatus,
        onError: _terimaGalat,
      );
    } on Object catch (galat) {
      LogDebug.instance.galat('Input suara: initialize gagal', galat);
      _siap = false;
    }
    return _siap;
  }

  @override
  Future<void> mulai(void Function(String) onHasil) async {
    if (!_siap && !await _inisialisasi()) {
      _saatGalat?.call(pesanTidakSiap);
      return;
    }

    _membatalkan = false;
    _teksTerakhir = '';
    _akhirDiterima = false;

    // Sisa sesi sebelumnya dibereskan lebih dulu. Tanpa ini pengenal native
    // masih menganggap dirinya mendengarkan dan menolak sesi baru tanpa kabar.
    await _rilis();

    if (await _dengar(onHasil)) return;

    LogDebug.instance.peringatan(
      'Input suara: pengenal diam, mencoba bangunkan ulang.',
    );
    await _rilis();

    if (await _dengar(onHasil)) return;

    _sesiAktif = false;
    LogDebug.instance.galat('Input suara: pengenal menolak sesi baru.');
    _saatGalat?.call(
      'Mikrofon belum bisa dipakai. Tutup lembar ini, lalu buka lagi.',
    );
  }

  /// Melepas mikrofon dari sesi mana pun.
  ///
  /// `cancel()` dipakai karena ia satu-satunya panggilan yang membersihkan flag
  /// `listening` native, dan aman dipanggil saat tidak ada sesi (native hanya
  /// menjawab `false`).
  Future<void> _rilis() async {
    _penutup?.cancel();
    _penutup = null;
    _sesiAktif = false;
    _mendengar = false;
    _sedangBerhenti = false;
    try {
      await _speech.cancel();
    } on Object {
      // Tidak ada sesi yang perlu dilepas.
    }
    await Future<void>.delayed(_jedaRilis);
  }

  /// Satu percobaan menyalakan mikrofon.
  ///
  /// `false` berarti tidak ada tanda kehidupan sama sekali dari pengenal.
  Future<bool> _dengar(void Function(String) onHasil) async {
    _mendengar = false;
    _sesiAktif = true;
    final kabar = Completer<bool>();
    _kabar = kabar;

    try {
      await _speech.listen(
        onResult: (hasil) => _terimaHasil(hasil, onHasil),
        listenOptions: SpeechListenOptions(
          localeId: bahasa,
          listenFor: batasDengar,
          pauseFor: _jedaSelesai,
          partialResults: true,
        ),
      );
    } on Object catch (galat) {
      _kabar = null;
      _sesiAktif = false;
      LogDebug.instance.galat('Input suara: listen ditolak', galat);
      _saatGalat?.call('Rekaman tidak bisa dimulai. Coba lagi.');
      return true;
    }

    // Status dan hasil datang lewat kanal terpisah, jadi tidak bisa dibaca dari
    // nilai kembalian `listen`. Beri waktu, jangan menyimpulkan terlalu cepat.
    final hidup =
        _mendengar ||
        await kabar.future.timeout(_tungguMulai, onTimeout: () => false);
    _kabar = null;

    if (!hidup) {
      _sesiAktif = false;
      LogDebug.instance.info(
        'Input suara: tidak ada kabar dari pengenal '
        '(isListening=${_speech.isListening}, '
        'status=${_speech.lastStatus.isEmpty ? '-' : _speech.lastStatus}).',
      );
      return false;
    }
    LogDebug.instance.info('Input suara: mikrofon menyala.');
    return true;
  }

  void _tandaHidup() {
    final kabar = _kabar;
    if (kabar != null && !kabar.isCompleted) kabar.complete(true);
  }

  void _terimaHasil(
    SpeechRecognitionResult hasil,
    void Function(String) onHasil,
  ) {
    // Hasil yang datang sesudah sesi ditutup tidak boleh menimpa isian yang
    // sudah terkirim ke formulir.
    if (!_sesiAktif) return;
    _tandaHidup();
    final teks = hasil.recognizedWords.trim();
    if (teks.isNotEmpty) {
      _teksTerakhir = teks;
      onHasil(teks);
    }
    if (hasil.finalResult) {
      _akhirDiterima = true;
      // Ucapan lengkap: tutup sekarang supaya formulir langsung terisi.
      unawaited(_selesaikan());
    }
  }

  @override
  Future<void> berhenti() async {
    if (!_sesiAktif) return;
    // Pengenal sudah diminta berhenti; `_selesaikan` tidak perlu meminta lagi.
    _sedangBerhenti = true;
    try {
      await _speech.stop();
    } on Object {
      await _selesaikan();
      return;
    }
    _jadwalkanTutup();
  }

  @override
  Future<void> batalkan() async {
    _membatalkan = true;
    // Selalu dilepas, walau sesi dianggap sudah selesai: keyakinan sisi Dart
    // bisa berbeda dari flag native, dan itulah yang membuat sesi berikutnya
    // ditolak tanpa kabar.
    await _rilis();
  }

  void _terimaStatus(String status) {
    _tandaHidup();
    final mendengar = status == 'listening';
    if (_mendengar != mendengar) {
      _mendengar = mendengar;
      LogDebug.instance.info('Input suara: status $status.');
    }

    if (status == 'done') {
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

  void _jadwalkanTutup() {
    if (!_sesiAktif || _penutup != null) return;
    _penutup = Timer(tungguHasilAkhir, () => unawaited(_selesaikan()));
  }

  /// Menutup sesi sekali saja, lalu memberi tahu pemanggil.
  ///
  /// `stop()` dipakai bila pengenal masih mendengarkan (supaya hasil akhirnya
  /// datang); `cancel()` dipakai bila tidak, untuk memastikan flag native
  /// benar-benar bersih sebelum sesi berikutnya.
  Future<void> _selesaikan() async {
    _penutup?.cancel();
    _penutup = null;
    if (!_sesiAktif) return;
    _sesiAktif = false;

    final batal = _membatalkan;
    _membatalkan = false;
    final sudahBerhenti = _sedangBerhenti;
    _sedangBerhenti = false;

    if (!sudahBerhenti) {
      try {
        if (_speech.isListening) {
          await _speech.stop();
        } else {
          await _speech.cancel();
        }
      } on Object {
        // Sesi memang sudah berakhir.
      }
    }

    if (batal) return;
    LogDebug.instance.info(
      'Input suara: sesi ditutup, ${_teksTerakhir.length} karakter dikenali.',
    );
    _saatSelesai?.call();
  }

  void _terimaGalat(SpeechRecognitionError galat) {
    _tandaHidup();
    final adaTeks = _teksTerakhir.isNotEmpty;
    unawaited(_selesaikan());
    if (adaTeks) {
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
  /// Pesan tidak boleh menuduh aplikasi lain: `ERROR_RECOGNIZER_BUSY` juga
  /// muncul saat sesi kita sendiri belum lepas.
  static String _pesanGalat(SpeechRecognitionError galat) {
    final kode = galat.errorMsg.toLowerCase();
    if (kode.contains('network')) {
      return 'Perekam suara butuh koneksi untuk mengenali ucapan.';
    }
    if (kode.contains('permission') || kode.contains('not_allowed')) {
      return 'Izin mikrofon belum diberikan. Aktifkan di Pengaturan.';
    }
    if (kode.contains('busy')) {
      return 'Mikrofon belum siap. Tunggu sebentar lalu coba lagi.';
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
