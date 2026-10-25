import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'key_manager.dart';

/// PIN disimpan sebagai hash Argon2id. Salt acak per instalasi.
///
/// Parameter mengikuti rekomendasi OWASP untuk Argon2id: memori 19 MiB,
/// 2 iterasi, paralelisme 1. Nilai lebih tinggi akan memperlambat pembukaan
/// aplikasi di perangkat menengah tanpa manfaat nyata, karena kunci database
/// sendiri sudah dilindungi Android Keystore.
class PinHasher {
  PinHasher({FlutterSecureStorage? penyimpanan})
      : _penyimpanan = penyimpanan ?? const FlutterSecureStorage();

  final FlutterSecureStorage _penyimpanan;

  static final Argon2id _argon = Argon2id(
    memory: 19456,
    iterations: 2,
    parallelism: 1,
    hashLength: 32,
  );

  Future<bool> sudahDiatur() async {
    final hash = await _penyimpanan.read(key: KunciAman.pinHash);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final salt = acakByte(16);
    final hash = await _hitung(pin, salt);
    await _penyimpanan.write(
      key: KunciAman.pinSalt,
      value: base64.encode(salt),
    );
    await _penyimpanan.write(
      key: KunciAman.pinHash,
      value: base64.encode(hash),
    );
  }

  Future<bool> verify(String pin) async {
    final saltB64 = await _penyimpanan.read(key: KunciAman.pinSalt);
    final hashB64 = await _penyimpanan.read(key: KunciAman.pinHash);
    if (saltB64 == null || hashB64 == null) return false;

    final hasil = await _hitung(pin, base64.decode(saltB64));
    return samaWaktu(hasil, base64.decode(hashB64));
  }

  Future<void> hapus() async {
    await _penyimpanan.delete(key: KunciAman.pinSalt);
    await _penyimpanan.delete(key: KunciAman.pinHash);
    await _penyimpanan.delete(key: KunciAman.pinGagalBerturut);
    await _penyimpanan.delete(key: KunciAman.pinTerkunciSampai);
  }

  /// Mencatat percobaan PIN yang gagal dan mengembalikan lama jeda dalam
  /// detik. 0 berarti masih boleh mencoba lagi segera.
  Future<int> catatGagal() async {
    final teks = await _penyimpanan.read(key: KunciAman.pinGagalBerturut);
    final jumlah = (int.tryParse(teks ?? '') ?? 0) + 1;

    final jeda = switch (jumlah) {
      < 5 => 0,
      < 10 => 30,
      < 15 => 300,
      _ => 900,
    };

    await _penyimpanan.write(
      key: KunciAman.pinGagalBerturut,
      value: '$jumlah',
    );
    if (jeda > 0) {
      final sampai =
          DateTime.now().add(Duration(seconds: jeda)).millisecondsSinceEpoch;
      await _penyimpanan.write(
        key: KunciAman.pinTerkunciSampai,
        value: '$sampai',
      );
    }
    return jeda;
  }

  /// Sisa waktu sebelum PIN boleh dicoba lagi.
  Future<Duration> sisaTerkunci() async {
    final teks = await _penyimpanan.read(key: KunciAman.pinTerkunciSampai);
    if (teks == null) return Duration.zero;
    final sampai = int.tryParse(teks);
    if (sampai == null) return Duration.zero;
    final sisa =
        DateTime.fromMillisecondsSinceEpoch(sampai).difference(DateTime.now());
    return sisa.isNegative ? Duration.zero : sisa;
  }

  Future<void> resetGagal() async {
    await _penyimpanan.delete(key: KunciAman.pinGagalBerturut);
    await _penyimpanan.delete(key: KunciAman.pinTerkunciSampai);
  }

  Future<List<int>> _hitung(String pin, List<int> salt) async {
    final kunci = await _argon.deriveKeyFromPassword(
      password: pin,
      nonce: salt,
    );
    return kunci.extractBytes();
  }
}

/// Perbandingan yang tidak membocorkan panjang kecocokan lewat waktu eksekusi.
bool samaWaktu(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var beda = 0;
  for (var i = 0; i < a.length; i++) {
    beda |= a[i] ^ b[i];
  }
  return beda == 0;
}
