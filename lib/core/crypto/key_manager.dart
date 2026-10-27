import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Nama kunci di secure storage. Nilai rahasia tidak pernah masuk database.
abstract final class KunciAman {
  static const String kunciDatabase = 'db_key_v1';
  static const String pinHash = 'pin_hash_v1';
  static const String pinSalt = 'pin_salt_v1';

  /// Parameter Argon2id yang dipakai menghitung [pinHash], ditulis sebagai
  /// `memori,iterasi,paralel`.
  ///
  /// Disimpan karena PIN bisa diadopsi dari amplop cadangan yang parameternya
  /// berbeda dengan versi aplikasi ini. Tanpa nilai ini, PIN hasil pemulihan
  /// tidak bisa diverifikasi dan pengguna terkunci di luar aplikasinya sendiri.
  static const String pinParam = 'pin_param_v1';

  static const String kunciAi = 'gemini_api_key_v1';
  static const String pinGagalBerturut = 'pin_gagal_v1';
  static const String pinTerkunciSampai = 'pin_terkunci_v1';
}

/// Mengelola kunci database yang disimpan di Android Keystore.
class KeyManager {
  KeyManager({FlutterSecureStorage? penyimpanan})
    : _penyimpanan = penyimpanan ?? const FlutterSecureStorage();

  final FlutterSecureStorage _penyimpanan;

  /// Kunci database 32 byte dalam bentuk hex, dibuat sekali saat instalasi.
  Future<String> kunciDatabase() async {
    final tersimpan = await _penyimpanan.read(key: KunciAman.kunciDatabase);
    if (tersimpan != null && tersimpan.length == 64) return tersimpan;

    final baru = acakHex(32);
    await _penyimpanan.write(key: KunciAman.kunciDatabase, value: baru);
    return baru;
  }

  /// Bentuk yang diterima `PRAGMA key`. Raw key menghindari PBKDF2 SQLCipher
  /// karena kunci ini sudah acak penuh, bukan passphrase manusia.
  ///
  /// Nilainya harus berupa *string* berkutip yang memuat literal `x'…'`.
  /// Menulis `PRAGMA key = x'…'` tanpa kutip menghasilkan syntax error karena
  /// pragma tidak menerima blob literal.
  Future<String> pragmaKey() async => formatPragmaKey(await kunciDatabase());

  Future<bool> hapusKunciDatabase() async {
    await _penyimpanan.delete(key: KunciAman.kunciDatabase);
    return true;
  }
}

/// Byte acak kriptografis dalam bentuk hex.
String acakHex(int panjangByte) {
  final acak = Random.secure();
  final byte = List<int>.generate(panjangByte, (_) => acak.nextInt(256));
  return byte.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Byte acak kriptografis.
List<int> acakByte(int panjang) {
  final acak = Random.secure();
  return List<int>.generate(panjang, (_) => acak.nextInt(256));
}

/// Membungkus hex kunci menjadi nilai `PRAGMA key` yang sah.
///
/// Keluarannya berbentuk `"x'hex'"`, yaitu string berkutip berisi literal hex.
/// Dipisah dari [KeyManager] supaya formatnya bisa diuji tanpa secure storage.
String formatPragmaKey(String hex) => '"x\'$hex\'"';
