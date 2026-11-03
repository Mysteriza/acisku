import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'key_manager.dart';

/// Hasil satu percobaan PIN.
class HasilCobaPin {
  const HasilCobaPin({required this.cocok, this.jeda = Duration.zero});

  final bool cocok;

  /// Jeda yang berlaku sesudah percobaan ini, baik karena PIN salah baru
  /// dicatat maupun karena percobaan sebelumnya masih mengunci.
  final Duration jeda;
}

/// PIN disimpan sebagai hash Argon2id. Salt acak per instalasi.///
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

  /// Parameter Argon2id bawaan, dipakai bila perangkat belum mencatat apa pun.
  static const int _memoriBawaan = 19456;
  static const int _iterasiBawaan = 2;
  static const int _paralelBawaan = 1;

  /// Jeda yang dipakai bila catatan penguncian ada tetapi tidak terbaca.
  static const Duration _jedaRusak = Duration(seconds: 30);

  Future<bool> sudahDiatur() async {
    final hash = await _penyimpanan.read(key: KunciAman.pinHash);
    return hash != null && hash.isNotEmpty;
  }

  /// Hash dan salt PIN yang tersimpan, atau `null` bila PIN tidak dipakai.
  ///
  /// Dipakai menurunkan kunci cadangan: pengguna sudah membuka aplikasi (PIN
  /// atau sidik jari), jadi mencadangkan tidak perlu menanyakan PIN lagi. Hash
  /// ini sendiri tidak pernah keluar dari perangkat.
  Future<({List<int> hash, List<int> salt})?> bahanCadangan() async {
    final hashB64 = await _penyimpanan.read(key: KunciAman.pinHash);
    final saltB64 = await _penyimpanan.read(key: KunciAman.pinSalt);
    if (hashB64 == null || saltB64 == null) return null;

    try {
      return (hash: base64.decode(hashB64), salt: base64.decode(saltB64));
    } on FormatException {
      return null;
    }
  }

  Future<void> setPin(String pin) async {
    await setPinDenganSalt(pin, salt: acakByte(16));
  }

  /// Menyimpan [pin] dengan salt dan parameter Argon2id tertentu.
  ///
  /// Dipakai saat memulihkan cadangan di perangkat baru: salt dan parameter
  /// diambil dari amplop cadangan, sehingga hash PIN di perangkat ini identik
  /// dengan hash yang dipakai membuat cadangan itu. Akibatnya kunci cadangan
  /// perangkat ini sama dengan kunci cadangan asal — mencadangkan maupun
  /// memulihkan berikutnya tidak perlu menanyakan PIN lagi.
  Future<void> setPinDenganSalt(
    String pin, {
    required List<int> salt,
    int memori = _memoriBawaan,
    int iterasi = _iterasiBawaan,
    int paralel = _paralelBawaan,
  }) async {
    final hash = await _hitung(pin, salt, memori, iterasi, paralel);
    await _penyimpanan.write(
      key: KunciAman.pinSalt,
      value: base64.encode(salt),
    );
    await _penyimpanan.write(
      key: KunciAman.pinParam,
      value: '$memori,$iterasi,$paralel',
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

    final parameter = await _bacaParameter();
    final hasil = await _hitung(
      pin,
      base64.decode(saltB64),
      parameter.memori,
      parameter.iterasi,
      parameter.paralel,
    );
    return samaWaktu(hasil, base64.decode(hashB64));
  }

  Future<void> hapus() async {
    await _penyimpanan.delete(key: KunciAman.pinSalt);
    await _penyimpanan.delete(key: KunciAman.pinHash);
    await _penyimpanan.delete(key: KunciAman.pinParam);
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

    await _penyimpanan.write(key: KunciAman.pinGagalBerturut, value: '$jumlah');
    if (jeda > 0) {
      final sampai = DateTime.now()
          .add(Duration(seconds: jeda))
          .millisecondsSinceEpoch;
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
    // Nilai rusak diperlakukan sebagai masih terkunci, bukan sebagai bebas:
    // keadaan yang tidak terbaca tidak boleh membuka jalan menebak PIN.
    if (sampai == null) return _jedaRusak;
    final sisa = DateTime.fromMillisecondsSinceEpoch(sampai)
        .difference(DateTime.now());
    return sisa.isNegative ? Duration.zero : sisa;
  }

  /// Satu percobaan PIN lewat penguncian yang sama untuk semua layar.
  ///
  /// [verify] hanya memeriksa kebenaran PIN. Setiap pemanggil yang lupa membaca
  /// [sisaTerkunci] dan mencatat kegagalan lewat [catatGagal] akan membuka
  /// jalan menebak tanpa batas — itulah yang dulu terjadi pada dialog tampilkan
  /// rahasia. Karena itu jalur yang dipakai UI adalah metode ini, bukan
  /// [verify].
  Future<HasilCobaPin> cobaPin(String pin) async {
    final sisa = await sisaTerkunci();
    if (sisa > Duration.zero) {
      return HasilCobaPin(cocok: false, jeda: sisa);
    }
    final cocok = await verify(pin);
    if (cocok) {
      await resetGagal();
      return const HasilCobaPin(cocok: true);
    }
    final detik = await catatGagal();
    return HasilCobaPin(cocok: false, jeda: Duration(seconds: detik));
  }

  Future<void> resetGagal() async {
    await _penyimpanan.delete(key: KunciAman.pinGagalBerturut);
    await _penyimpanan.delete(key: KunciAman.pinTerkunciSampai);
  }

  Future<List<int>> _hitung(
    String pin,
    List<int> salt, [
    int memori = _memoriBawaan,
    int iterasi = _iterasiBawaan,
    int paralel = _paralelBawaan,
  ]) async {
    final argon =
        memori == _memoriBawaan &&
            iterasi == _iterasiBawaan &&
            paralel == _paralelBawaan
        ? _argon
        : Argon2id(
            memory: memori,
            iterations: iterasi,
            parallelism: paralel,
            hashLength: 32,
          );
    final kunci = await argon.deriveKeyFromPassword(password: pin, nonce: salt);
    return kunci.extractBytes();
  }

  /// Parameter Argon2id yang dipakai hash PIN tersimpan.
  Future<({int memori, int iterasi, int paralel})> _bacaParameter() async {
    final teks = await _penyimpanan.read(key: KunciAman.pinParam);
    final bagian = teks?.split(',');
    if (bagian == null || bagian.length != 3) {
      return (
        memori: _memoriBawaan,
        iterasi: _iterasiBawaan,
        paralel: _paralelBawaan,
      );
    }

    return (
      memori: int.tryParse(bagian[0]) ?? _memoriBawaan,
      iterasi: int.tryParse(bagian[1]) ?? _iterasiBawaan,
      paralel: int.tryParse(bagian[2]) ?? _paralelBawaan,
    );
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
