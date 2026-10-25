import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../errors/failure.dart';
import 'key_manager.dart';

/// Mode kunci yang dipakai saat berkas dibuat.
abstract final class ModeKunciBackup {
  /// KEK diturunkan dari passphrase. Bisa dibuka di perangkat lain.
  static const int passphrase = 1;

  /// KEK diturunkan dari kunci database perangkat. Backup selalu bisa dibuat
  /// tanpa interaksi, tetapi hanya bisa dibuka di perangkat yang sama.
  static const int perangkat = 2;
}

/// Enkripsi berkas backup dengan envelope key.
///
/// Susunan berkas:
/// `ACS1` | versi | mode(1) | salt(16) | nonceBungkus(12) |
/// CEK terbungkus(48) | nonceData(12) | ciphertext | tag(16)
///
/// Backup otomatis harus berjalan tanpa dialog. Karena itu ada dua sumber KEK:
/// passphrase pemulihan bila pengguna sudah membuatnya, atau kunci database
/// perangkat sebagai cadangan. Tanpa opsi kedua, backup otomatis mustahil
/// tanpa menyimpan passphrase.
class BackupCipher {
  BackupCipher({FlutterSecureStorage? penyimpanan, KeyManager? keyManager})
    : _penyimpanan = penyimpanan ?? const FlutterSecureStorage(),
      _keyManager = keyManager ?? KeyManager(penyimpanan: penyimpanan);

  final FlutterSecureStorage _penyimpanan;
  final KeyManager _keyManager;

  static const List<int> _magic = [0x41, 0x43, 0x53, 0x31]; // "ACS1"
  static const int versiBerlaku = 1;
  static const int _ukuranSalt = 16;
  static const int _ukuranNonce = 12;
  static const int _ukuranTag = 16;
  static const int _ukuranCek = 32;
  static const int _panjangHeader = 6 + _ukuranSalt + _ukuranNonce + _ukuranCek;

  static final Argon2id _argon = Argon2id(
    memory: 65536,
    iterations: 3,
    parallelism: 2,
    hashLength: 32,
  );
  static final AesGcm _aes = AesGcm.with256bits();
  static final Sha256 _sha256 = Sha256();

  Future<bool> punyaPassphrase() async {
    final kunci = await _penyimpanan.read(key: KunciAman.kunciBackup);
    return kunci != null && kunci.isNotEmpty;
  }

  /// Menyiapkan KEK dari passphrase. Salt disimpan, passphrase tidak.
  Future<void> siapkanPassphrase(String passphrase) async {
    final salt = acakByte(_ukuranSalt);
    final kek = await _turunanKek(passphrase, salt);
    await _penyimpanan.write(
      key: KunciAman.saltBackup,
      value: base64.encode(salt),
    );
    await _penyimpanan.write(
      key: KunciAman.kunciBackup,
      value: base64.encode(kek),
    );
  }

  Future<void> hapusPassphrase() async {
    await _penyimpanan.delete(key: KunciAman.saltBackup);
    await _penyimpanan.delete(key: KunciAman.kunciBackup);
  }

  /// Mengenkripsi snapshot. Selalu berhasil tanpa dialog.
  Future<Uint8List> encrypt(Map<String, dynamic> snapshot) async {
    final kekPassphrase = await _penyimpanan.read(key: KunciAman.kunciBackup);
    final saltPassphrase = await _penyimpanan.read(key: KunciAman.saltBackup);
    final pakaiPassphrase = kekPassphrase != null && saltPassphrase != null;

    final mode = pakaiPassphrase
        ? ModeKunciBackup.passphrase
        : ModeKunciBackup.perangkat;
    final salt = pakaiPassphrase
        ? base64.decode(saltPassphrase)
        : acakByte(_ukuranSalt);
    final kek = pakaiPassphrase
        ? base64.decode(kekPassphrase)
        : await _kekPerangkat();

    return bungkusDenganKek(
      snapshot: snapshot,
      kek: kek,
      salt: salt,
      mode: mode,
    );
  }

  /// Bagian murni dari [encrypt]: tidak menyentuh penyimpanan platform,
  /// sehingga bisa diuji tanpa Android Keystore.
  @visibleForTesting
  static Future<Uint8List> bungkusDenganKek({
    required Map<String, dynamic> snapshot,
    required List<int> kek,
    required List<int> salt,
    required int mode,
  }) async {
    final cek = acakByte(_ukuranCek);
    final nonceBungkus = acakByte(_ukuranNonce);
    final nonceData = acakByte(_ukuranNonce);

    final terbungkus = await _aes.encrypt(
      cek,
      secretKey: SecretKey(kek),
      nonce: nonceBungkus,
    );
    final kotak = await _aes.encrypt(
      utf8.encode(jsonEncode(snapshot)),
      secretKey: SecretKey(cek),
      nonce: nonceData,
    );

    return Uint8List.fromList([
      ..._magic,
      versiBerlaku,
      mode,
      ...salt,
      ...nonceBungkus,
      ...terbungkus.cipherText,
      ...terbungkus.mac.bytes,
      ...nonceData,
      ...kotak.cipherText,
      ...kotak.mac.bytes,
    ]);
  }

  /// Membuka berkas backup.
  ///
  /// [passphrase] wajib untuk berkas mode passphrase. Untuk berkas mode
  /// perangkat, passphrase diabaikan karena kuncinya terikat perangkat.
  Future<Map<String, dynamic>> decrypt(
    Uint8List berkas, {
    String? passphrase,
  }) async {
    if (berkas.length < _panjangHeader + _ukuranNonce + _ukuranTag) {
      throw const BackupFormatException('Berkas backup tidak lengkap.');
    }
    for (var i = 0; i < _magic.length; i++) {
      if (berkas[i] != _magic[i]) {
        throw const BackupFormatException('Berkas ini bukan backup Acisku.');
      }
    }
    if (berkas[4] != versiBerlaku) {
      throw const BackupFormatException(
        'Versi backup tidak didukung aplikasi ini.',
      );
    }
    final mode = berkas[5];
    if (mode != ModeKunciBackup.passphrase &&
        mode != ModeKunciBackup.perangkat) {
      throw const BackupFormatException('Mode kunci backup tidak dikenali.');
    }

    var posisi = 6;
    final salt = berkas.sublist(posisi, posisi + _ukuranSalt);
    posisi += _ukuranSalt;
    final nonceBungkus = berkas.sublist(posisi, posisi + _ukuranNonce);
    posisi += _ukuranNonce;
    final cekTerenkripsi = berkas.sublist(posisi, posisi + _ukuranCek);
    posisi += _ukuranCek;
    final tagBungkus = berkas.sublist(posisi, posisi + _ukuranTag);
    posisi += _ukuranTag;
    final nonceData = berkas.sublist(posisi, posisi + _ukuranNonce);
    posisi += _ukuranNonce;
    final terenkripsi = berkas.sublist(posisi, berkas.length - _ukuranTag);
    final tagData = berkas.sublist(berkas.length - _ukuranTag);

    final List<int> kek;
    if (mode == ModeKunciBackup.passphrase) {
      if (passphrase == null || passphrase.isEmpty) {
        throw const BackupFormatException(
          'Backup ini memerlukan passphrase pemulihan.',
        );
      }
      kek = await _turunanKek(passphrase, salt);
    } else {
      kek = await _kekPerangkat();
    }

    late final SecretKey cek;
    try {
      final cekBytes = await _aes.decrypt(
        SecretBox(cekTerenkripsi, nonce: nonceBungkus, mac: Mac(tagBungkus)),
        secretKey: SecretKey(kek),
      );
      cek = SecretKey(cekBytes);
    } on SecretBoxAuthenticationError {
      throw const BackupAuthException();
    }

    late final List<int> jelas;
    try {
      jelas = await _aes.decrypt(
        SecretBox(terenkripsi, nonce: nonceData, mac: Mac(tagData)),
        secretKey: cek,
      );
    } on SecretBoxAuthenticationError {
      throw const BackupAuthException();
    }

    try {
      final hasil = jsonDecode(utf8.decode(jelas));
      if (hasil is! Map<String, dynamic>) {
        throw const BackupFormatException('Isi backup tidak dikenali.');
      }
      return hasil;
    } on FormatException {
      throw const BackupFormatException('Isi backup tidak dapat dibaca.');
    }
  }

  /// Kunci enkripsi yang terikat perangkat, diturunkan dari kunci database
  /// yang tersimpan di Android Keystore. Cukup untuk backup otomatis, tidak
  /// bisa dipakai untuk pindah perangkat.
  Future<List<int>> _kekPerangkat() async {
    final kunciDatabase = await _keyManager.kunciDatabase();
    final hash = await _sha256.hash(
      utf8.encode('acisku-backup|$kunciDatabase'),
    );
    return hash.bytes;
  }

  Future<List<int>> _turunanKek(String passphrase, List<int> salt) =>
      turunanKekPassphrase(passphrase, salt);

  /// Derivasi Argon2id yang dipakai untuk mengubah passphrase menjadi KEK.
  /// Dipisah supaya pengujian bisa membangun berkas dengan kunci yang sama.
  @visibleForTesting
  static Future<List<int>> turunanKekPassphrase(
    String passphrase,
    List<int> salt,
  ) async {
    final kunci = await _argon.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
    return kunci.extractBytes();
  }
}
