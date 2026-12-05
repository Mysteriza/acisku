import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../errors/failure.dart';

/// Alamat dasar server cadangan.
///
/// Kosong secara bawaan: repo publik tidak membawa alamat server pribadi.
/// Isi lewat `--dart-define=ACISKU_BACKUP_URL=https://...` saat build.
const String urlServerCadangan = String.fromEnvironment('ACISKU_BACKUP_URL');

/// Waktu tunggu setiap permintaan ke server cadangan.
const Duration batasWaktuCadangan = Duration(seconds: 15);

/// Batas ukuran isi cadangan yang mau diunduh dan dipulihkan.
///
/// Cadangan normal berukuran puluhan kilobyte; batas ini mencegah server (atau
/// koneksi yang dibajak) mengirim ratusan megabyte sampai memori penuh.
const int batasUkuranCadangan = 16 * 1024 * 1024;

/// Batas badan balasan `POST /backup` yang mau dibaca sebelum dihentikan.
///
/// Isi balasan pengiriman tidak pernah dipakai. Angka ini menjaga agar server
/// tidak bisa memaksa aplikasi membaca badan tanpa henti setelah statusnya
/// diketahui.
const int batasBalasanKirim = 64 * 1024;

/// Token yang dikirim saat build:
///
/// ```powershell
/// flutter build apk --release --dart-define-from-file=acisku.token.json
/// ```
///
/// Dipakai hanya untuk mengisi penyimpanan aman pada instalasi baru; token
/// yang sudah ada di perangkat tidak pernah ditimpa.
const String tokenDariBuild = String.fromEnvironment('ACISKU_BACKUP_TOKEN');

/// Tempat menyimpan token cadangan.
///
/// Dipisah sebagai antarmuka supaya pengiriman dan pemulihan bisa diuji tanpa
/// Android Keystore.
abstract class PenyimpananToken {
  Future<String?> baca();
  Future<void> tulis(String nilai);
  Future<void> hapus();
}

/// Penyimpanan token di Android Keystore lewat `flutter_secure_storage`.
///
/// Token punya namespace Keystore sendiri, terpisah dari kunci database dan
/// PIN, sehingga kegagalan pada salah satu tidak ikut menghapus yang lain.
/// `resetOnError: false` dipakai supaya kegagalan dekripsi menjadi galat, bukan
/// pembersihan otomatis yang menghilangkan token tanpa jejak.
class PenyimpananTokenAman implements PenyimpananToken {
  PenyimpananTokenAman([FlutterSecureStorage? penyimpanan])
    : _penyimpanan = penyimpanan ?? const FlutterSecureStorage(aOptions: _opsi);

  static const String kunci = 'backup_token_v1';

  static const AndroidOptions _opsi = AndroidOptions(
    storageNamespace: 'acisku_cadangan',
    resetOnError: false,
  );

  final FlutterSecureStorage _penyimpanan;

  @override
  Future<String?> baca() => _penyimpanan.read(key: kunci);

  @override
  Future<void> tulis(String nilai) =>
      _penyimpanan.write(key: kunci, value: nilai);

  @override
  Future<void> hapus() => _penyimpanan.delete(key: kunci);
}

/// Satu berkas cadangan yang tersimpan di server.
class CadanganInfo {
  const CadanganInfo({required this.id, this.waktu, this.ukuran});

  final String id;
  final DateTime? waktu;
  final int? ukuran;
}

/// Klien server cadangan Acisku.
///
/// Semua kegagalan dilempar sebagai [RemoteBackupFailure] dengan pesan yang
/// aman ditampilkan, sehingga lapisan UI tidak perlu menerjemahkan kode HTTP.
class BackupRemote {
  BackupRemote({
    http.Client? klien,
    PenyimpananToken? penyimpanan,
    String? urlServer,
  }) : _klien = klien ?? http.Client(),
       _penyimpanan = penyimpanan ?? PenyimpananTokenAman(),
       _urlServer = urlServer ?? urlServerCadangan;

  final http.Client _klien;
  final PenyimpananToken _penyimpanan;
  final String _urlServer;

  String _server() {
    if (_urlServer.isEmpty) {
      throw const RemoteBackupFailure(
        'Server cadangan belum diatur di build ini.',
      );
    }
    return _urlServer;
  }

  /// Mengisi penyimpanan aman dengan token dari build bila belum ada token.
  ///
  /// Mengembalikan `true` bila token dari build dipakai. Token yang sudah ada
  /// tidak ditimpa, sehingga token yang diisi pengguna lewat aplikasi menang.
  Future<bool> siapkanToken() async {
    if (tokenDariBuild.isEmpty) return false;
    try {
      final ada = await _penyimpanan.baca();
      if (ada != null && ada.isNotEmpty) return false;
      await _penyimpanan.tulis(tokenDariBuild);
      return true;
    } on Object {
      return false;
    }
  }

  /// Token yang sedang tersimpan, atau `null` bila belum diatur.
  Future<String?> tokenTersimpan() async {
    try {
      return await _penyimpanan.baca();
    } on Object {
      return null;
    }
  }

  Future<bool> punyaToken() async {
    final token = await tokenTersimpan();
    return token != null && token.isNotEmpty;
  }

  /// Menyimpan token dari pengguna ke Android Keystore.
  Future<void> simpanToken(String token) => _penyimpanan.tulis(token.trim());

  Future<void> hapusToken() => _penyimpanan.hapus();

  /// Mengirim muatan cadangan dan menunggu hasilnya.
  ///
  /// Melempar [RemoteBackupFailure] bila token belum ada, server menolak, atau
  /// jaringan gagal — pemanggil yang menentukan apakah pesannya ditampilkan.
  Future<void> kirim(Map<String, Object?> muatan) async {
    final token = await _token();
    final permintaan = http.Request('POST', Uri.parse('${_server()}/backup'))
      ..headers.addAll(_header(token))
      ..body = jsonEncode(muatan);

    final http.StreamedResponse balasan;
    try {
      balasan = await _klien.send(permintaan).timeout(batasWaktuCadangan);
    } on TimeoutException {
      throw const RemoteBackupFailure(
        'Server cadangan tidak merespons. Coba lagi nanti.',
      );
    } on http.ClientException {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    } on Object {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    }

    // Badan balasan tidak dipakai. Tetap dibaca sedikit lalu dihentikan:
    // `post` biasa menampung seluruh badan di memori, jadi server yang membalas
    // ratusan megabyte bisa menghabiskan RAM walau isinya tidak pernah dibaca.
    await _buangBadan(balasan);

    if (balasan.statusCode < 200 || balasan.statusCode >= 300) {
      throw _galatStatus(balasan.statusCode);
    }
  }

  /// Membuang badan balasan tanpa menampungnya.
  ///
  /// Dibaca maksimal [batasBalasanKirim] lalu langganannya dibatalkan; sisa
  /// badan tidak pernah masuk memori aplikasi.
  Future<void> _buangBadan(http.StreamedResponse balasan) async {
    final pembaca = StreamIterator<List<int>>(balasan.stream);
    var total = 0;
    try {
      while (total < batasBalasanKirim && await pembaca.moveNext()) {
        total += pembaca.current.length;
      }
    } on Object {
      // Badan memang tidak dipakai; gagal membacanya bukan gagal mengirim.
    } finally {
      try {
        await pembaca.cancel();
      } on Object {
        // Sama: koneksi boleh ditutup paksa setelah status terbaca.
      }
    }
  }

  /// Daftar cadangan di server, terbaru dulu.
  Future<List<CadanganInfo>> daftar() async {
    final token = await _token();
    final teks = await _unduh(Uri.parse('${_server()}/backups'), token);

    final isi = _json(teks);
    final baris = isi['backups'];
    if (baris is! List) return const [];

    return [
      for (final item in baris.whereType<Map>())
        if (item['id'] != null)
          CadanganInfo(
            id: item['id'].toString(),
            waktu: _waktu(item['time']),
            ukuran: item['bytes'] is num
                ? (item['bytes'] as num).toInt()
                : null,
          ),
    ];
  }

  /// Isi satu cadangan, apa adanya.
  Future<Map<String, dynamic>> ambil(String id) async {
    final token = await _token();
    final teks = await _unduh(
      Uri.parse('${_server()}/backup/${Uri.encodeComponent(id)}'),
      token,
    );
    return _json(teks);
  }

  /// Mengunduh isi balasan dengan batas yang benar-benar menghentikan bacaan.
  ///
  /// Memeriksa panjang setelah seluruh badan masuk memori tidak membatasi apa
  /// pun: server yang mengirim ratusan megabyte tetap menghabiskan memori lebih
  /// dulu. Karena itu bacaan dilakukan potongan demi potongan dan berhenti
  /// begitu melewati [batasUkuranCadangan].
  Future<String> _unduh(Uri alamat, String token) async {
    final http.StreamedResponse balasan;
    try {
      balasan = await _klien
          .send(http.Request('GET', alamat)..headers.addAll(_header(token)))
          .timeout(batasWaktuCadangan);
    } on TimeoutException {
      throw const RemoteBackupFailure(
        'Server cadangan tidak merespons. Coba lagi nanti.',
      );
    } on http.ClientException {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    } on Object {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    }

    if (balasan.statusCode < 200 || balasan.statusCode >= 300) {
      throw _galatStatus(balasan.statusCode);
    }

    // Content-Length boleh dipakai lebih dulu supaya badan besar ditolak tanpa
    // dibaca sama sekali; server boleh tidak mengirimnya.
    final panjang = balasan.contentLength;
    if (panjang != null && panjang > batasUkuranCadangan) {
      throw const RemoteBackupFailure(
        'Isi cadangan terlalu besar untuk dipulihkan di perangkat ini.',
      );
    }

    final potongan = <int>[];
    var total = 0;
    await for (final bagian in balasan.stream) {
      total += bagian.length;
      if (total > batasUkuranCadangan) {
        throw const RemoteBackupFailure(
          'Isi cadangan terlalu besar untuk dipulihkan di perangkat ini.',
        );
      }
      potongan.addAll(bagian);
    }

    try {
      return utf8.decode(potongan);
    } on FormatException {
      throw const RemoteBackupFailure(
        'Balasan server cadangan tidak dikenali.',
      );
    }
  }

  Future<String> _token() async {
    final String? token;
    try {
      token = await _penyimpanan.baca();
    } on Object {
      throw const RemoteBackupFailure(
        'Token cadangan tidak bisa dibaca di perangkat ini.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const RemoteBackupFailure('Token cadangan belum diatur.');
    }
    return token;
  }

  Map<String, String> _header(String token) => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  /// Satu pintu untuk semua permintaan: seragamkan kegagalan jaringan dan kode
  /// HTTP menjadi pesan berbahasa Indonesia.
  RemoteBackupFailure _galatStatus(int status) {
    return switch (status) {
      // Token salah tidak akan menjadi benar dengan dicoba ulang, jadi
      // kegagalannya dicatat dan ditampilkan sampai pengguna menggantinya.
      401 || 403 => const RemoteBackupFailure(
        'Token cadangan salah atau tidak berlaku.',
        permanen: true,
      ),
      404 => const RemoteBackupFailure('Cadangan tidak ditemukan di server.'),
      429 => const RemoteBackupFailure(
        'Terlalu banyak permintaan ke server. Coba lagi sebentar.',
      ),
      _ => const RemoteBackupFailure(
        'Server cadangan sedang bermasalah. Coba lagi nanti.',
      ),
    };
  }

  Map<String, dynamic> _json(String teks) {
    try {
      final isi = jsonDecode(teks);
      if (isi is Map<String, dynamic>) return isi;
      if (isi is Map) return isi.cast<String, dynamic>();
    } on FormatException {
      // Jatuh ke galat di bawah.
    }
    throw const RemoteBackupFailure('Balasan server cadangan tidak dikenali.');
  }

  /// Server boleh mengirim waktu sebagai ISO-8601 atau epoch (detik/milidetik).
  DateTime? _waktu(Object? nilai) {
    if (nilai is num) {
      final angka = nilai.toInt();
      final milidetik = angka > 100000000000 ? angka : angka * 1000;
      return DateTime.fromMillisecondsSinceEpoch(milidetik);
    }
    if (nilai is String) {
      final terurai = DateTime.tryParse(nilai);
      if (terurai != null) return terurai.toLocal();
      final angka = int.tryParse(nilai);
      if (angka != null) return _waktu(angka);
    }
    return null;
  }
}
