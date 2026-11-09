import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../errors/failure.dart';

/// Alamat dasar server cadangan Acisku.
const String urlServerCadangan = 'https://server-cadangan.example';

/// Waktu tunggu setiap permintaan ke server cadangan.
const Duration batasWaktuCadangan = Duration(seconds: 15);

/// Batas ukuran isi cadangan yang mau diunduh dan dipulihkan.
///
/// Cadangan normal berukuran puluhan kilobyte; batas ini mencegah server (atau
/// koneksi yang dibajak) mengirim ratusan megabyte sampai memori penuh.
const int batasUkuranCadangan = 16 * 1024 * 1024;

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
  BackupRemote({http.Client? klien, PenyimpananToken? penyimpanan})
    : _klien = klien ?? http.Client(),
      _penyimpanan = penyimpanan ?? PenyimpananTokenAman();

  final http.Client _klien;
  final PenyimpananToken _penyimpanan;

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
    await _minta(
      () => _klien.post(
        Uri.parse('$urlServerCadangan/backup'),
        headers: _header(token),
        body: jsonEncode(muatan),
      ),
    );
  }

  /// Daftar cadangan di server, terbaru dulu.
  Future<List<CadanganInfo>> daftar() async {
    final token = await _token();
    final teks = await _unduh(Uri.parse('$urlServerCadangan/backups'), token);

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
      Uri.parse('$urlServerCadangan/backup/${Uri.encodeComponent(id)}'),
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
  Future<http.Response> _minta(Future<http.Response> Function() jalan) async {
    final http.Response balasan;
    try {
      balasan = await jalan().timeout(batasWaktuCadangan);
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

    if (balasan.statusCode >= 200 && balasan.statusCode < 300) return balasan;

    throw _galatStatus(balasan.statusCode);
  }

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
