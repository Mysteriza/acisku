import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../crypto/key_manager.dart';

/// Penanda muatan cadangan yang sudah dienkripsi aplikasi.
const String formatCadanganTerenkripsi = 'acisku-cadangan-terenkripsi';

/// Versi amplop terenkripsi. Dinaikkan bila susunan amplop berubah.
///
/// Versi 1: kunci = Argon2id(PIN, salt) dipakai langsung.
/// Versi 2: kunci = HKDF(Argon2id(PIN, pin_salt)), sehingga perangkat yang
/// sudah memegang hash PIN bisa mengenkripsi **tanpa menanyakan PIN lagi**.
const int versiAmplop = 2;

/// Algoritma KDF yang ditulis di amplop.
const String algoArgonLangsung = 'argon2id';
const String algoHkdfDariPin = 'hkdf-sha256';

/// Parameter Argon2id untuk menurunkan kunci dari PIN.
///
/// Sama dengan parameter hash PIN: 19 MiB, 2 iterasi. Cukup mahal untuk
/// menahan tebak PIN dari berkas cadangan, tetapi masih di bawah setengah detik
/// di ponsel menengah.
const int _memoriArgon = 19456;
const int _iterasiArgon = 2;
const int _paralelArgon = 1;

/// Info HKDF, memisahkan pemakaian kunci ini dari pemakaian lain.
const String _infoHkdf = 'acisku-cadangan-v2';

/// Batas parameter KDF yang masih diterima dari amplop.
///
/// Server menyimpan amplop, jadi angkanya tidak boleh dipercaya mentah-mentah:
/// `memori` raksasa menghabiskan RAM HP saat pemulihan, sedangkan nilai terlalu
/// kecil membuat hash PIN murah ditebak.
const int _memoriMinimum = 8192;
const int _memoriMaksimum = 65536;
const int _iterasiMaksimum = 10;
const int _paralelMaksimum = 4;

/// Kunci cadangan beserta parameter yang dipakai menurunkannya.
///
/// [salt] ikut disimpan di amplop supaya perangkat lain bisa menurunkan kunci
/// yang sama. [pinSalt] adalah salt PIN perangkat yang membuat cadangan; hanya
/// ada pada amplop versi 2 dan dipakai perangkat lain untuk menghitung ulang
/// hash PIN dari PIN yang diketik pengguna.
class KunciCadangan {
  const KunciCadangan({
    required this.kunci,
    required this.salt,
    this.pinSalt,
    this.algo = algoHkdfDariPin,
    this.memori = _memoriArgon,
    this.iterasi = _iterasiArgon,
    this.paralel = _paralelArgon,
  });

  final List<int> kunci;
  final List<int> salt;
  final List<int>? pinSalt;
  final String algo;
  final int memori;
  final int iterasi;
  final int paralel;

  /// Menurunkan kunci dari hash PIN yang sudah tersimpan di Android Keystore.
  ///
  /// Ini jalur utama saat mencadangkan: aplikasi sudah membuktikan identitas
  /// pengguna ketika dibuka (PIN atau sidik jari), jadi PIN tidak perlu
  /// ditanyakan lagi dan tidak ada Argon2id yang harus dijalankan — HKDF hanya
  /// butuh mikrodetik.
  static Future<KunciCadangan> dariHashPin(
    List<int> hashPin, {
    List<int>? salt,
    List<int>? pinSalt,
    int memori = _memoriArgon,
    int iterasi = _iterasiArgon,
    int paralel = _paralelArgon,
  }) async {
    final garam = salt ?? acakByte(16);
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final turunan = await hkdf.deriveKey(
      secretKey: SecretKey(hashPin),
      nonce: garam,
      info: utf8.encode(_infoHkdf),
    );

    return KunciCadangan(
      kunci: await turunan.extractBytes(),
      salt: garam,
      pinSalt: pinSalt,
      algo: algoHkdfDariPin,
      memori: memori,
      iterasi: iterasi,
      paralel: paralel,
    );
  }

  /// Menurunkan kunci dari PIN yang diketik pengguna (jalur pemulihan).
  ///
  /// [pinSalt] wajib: itu salt PIN perangkat asal, yang ikut tersimpan di
  /// amplop. Hasilnya sama dengan [dariHashPin] karena hash PIN-nya identik.
  static Future<KunciCadangan> dariPin(
    String pin, {
    required List<int> pinSalt,
    List<int>? salt,
    int memori = _memoriArgon,
    int iterasi = _iterasiArgon,
    int paralel = _paralelArgon,
  }) async {
    final hash = await hashPin(pin, pinSalt, memori, iterasi, paralel);
    return dariHashPin(
      hash,
      salt: salt,
      pinSalt: pinSalt,
      memori: memori,
      iterasi: iterasi,
      paralel: paralel,
    );
  }
}

/// Argon2id untuk PIN → 32 byte. Dipakai bersama oleh hash PIN dan cadangan.
Future<List<int>> hashPin(
  String pin,
  List<int> salt, [
  int memori = _memoriArgon,
  int iterasi = _iterasiArgon,
  int paralel = _paralelArgon,
]) async {
  final argon = Argon2id(
    memory: memori,
    iterations: iterasi,
    parallelism: paralel,
    hashLength: 32,
  );
  final turunan = await argon.deriveKeyFromPassword(password: pin, nonce: salt);
  return turunan.extractBytes();
}

/// Membungkus muatan cadangan menjadi amplop terenkripsi AES-256-GCM.
///
/// PIN tidak pernah ikut dikirim; yang tersimpan di amplop hanya salt dan
/// parameter KDF. Tanpa PIN yang benar, isi cadangan tidak bisa dibuka — bahkan
/// oleh server yang menyimpannya.
Future<Map<String, Object?>> bungkusCadangan(
  Map<String, Object?> muatan,
  KunciCadangan kunci,
) async {
  final algo = AesGcm.with256bits();
  final nonce = acakByte(12);
  final kotak = await algo.encrypt(
    utf8.encode(jsonEncode(muatan)),
    secretKey: SecretKey(kunci.kunci),
    nonce: nonce,
  );

  // AES-GCM di `cryptography` memisahkan tag; disatukan supaya formatnya sama
  // dengan GCM pada umumnya (ciphertext diikuti tag 16 byte).
  final isi = <int>[...kotak.cipherText, ...kotak.mac.bytes];

  return {
    'format': formatCadanganTerenkripsi,
    'versi': versiAmplop,
    'kdf': {
      'algo': kunci.algo,
      'salt': base64.encode(kunci.salt),
      if (kunci.pinSalt != null) 'pin_salt': base64.encode(kunci.pinSalt!),
      'memori': kunci.memori,
      'iterasi': kunci.iterasi,
      'paralel': kunci.paralel,
    },
    'nonce': base64.encode(nonce),
    'isi': base64.encode(isi),
  };
}

/// `true` bila [muatan] berbentuk amplop terenkripsi.
bool cadanganTerenkripsi(Map<String, dynamic> muatan) =>
    muatan['format'] == formatCadanganTerenkripsi;

/// Salt PIN perangkat asal yang tercatat di amplop, bila ada.
///
/// Dipakai untuk memutuskan apakah perangkat ini bisa membuka cadangan tanpa
/// menanyakan PIN (salt-nya sama dengan salt PIN lokal).
List<int>? pinSaltAmplop(Map<String, dynamic> amplop) {
  final kdf = amplop['kdf'];
  if (kdf is! Map) return null;
  final teks = kdf['pin_salt'];
  if (teks is! String) return null;
  try {
    return base64.decode(teks);
  } on FormatException {
    return null;
  }
}

/// Salt PIN dan parameter Argon2id yang tercatat di amplop versi 2.
///
/// Dipakai perangkat baru saat memulihkan: hash PIN dihitung ulang memakai
/// nilai-nilai ini, sehingga perangkat baru memegang hash yang **sama persis**
/// dengan perangkat pembuat cadangan. Sesudah itu perangkat baru bisa
/// mencadangkan dan memulihkan tanpa menanyakan PIN lagi.
typedef ParameterPin = ({List<int> salt, int memori, int iterasi, int paralel});

/// [ParameterPin] dari amplop, atau `null` bila amplop tidak memuatnya
/// (cadangan lama tanpa amplop, atau amplop versi 1).
///
/// Parameter yang tidak masuk akal ditolak, bukan dipakai: server adalah pihak
/// yang menyimpan amplop, jadi nilai di dalamnya tidak boleh dipercaya begitu
/// saja. `memori` raksasa akan menghabiskan RAM perangkat saat pemulihan, dan
/// `memori`/`iterasi` yang terlalu kecil membuat hash PIN murah ditebak.
ParameterPin? parameterPinAmplop(Map<String, dynamic> amplop) {
  final kdf = amplop['kdf'];
  if (kdf is! Map) return null;
  if ((kdf['algo'] as String?) != algoHkdfDariPin) return null;

  final salt = pinSaltAmplop(amplop);
  if (salt == null || salt.length < 8) return null;

  final parameter = parameterWajar(kdf);
  if (parameter == null) return null;

  return (
    salt: salt,
    memori: parameter.memori,
    iterasi: parameter.iterasi,
    paralel: parameter.paralel,
  );
}

/// Parameter KDF dari amplop, atau `null` bila di luar batas yang diterima.
({int memori, int iterasi, int paralel})? parameterWajar(Map kdf) {
  final memori = (kdf['memori'] as num?)?.toInt() ?? _memoriArgon;
  final iterasi = (kdf['iterasi'] as num?)?.toInt() ?? _iterasiArgon;
  final paralel = (kdf['paralel'] as num?)?.toInt() ?? _paralelArgon;

  final wajar =
      memori >= _memoriMinimum &&
      memori <= _memoriMaksimum &&
      iterasi >= 1 &&
      iterasi <= _iterasiMaksimum &&
      paralel >= 1 &&
      paralel <= _paralelMaksimum;
  if (!wajar) return null;

  return (memori: memori, iterasi: iterasi, paralel: paralel);
}

/// Salt per-cadangan (bukan salt PIN) yang tercatat di amplop.
///
/// Wajib dipakai saat menurunkan ulang kunci: tanpa salt ini kuncinya berbeda.
List<int>? saltAmplop(Map<String, dynamic> amplop) {
  final kdf = amplop['kdf'];
  if (kdf is! Map) return null;
  final teks = kdf['salt'];
  if (teks is! String) return null;
  try {
    return base64.decode(teks);
  } on FormatException {
    return null;
  }
}

/// Membuka amplop dengan kunci yang sudah diturunkan (tanpa PIN).
///
/// `null` berarti kunci tidak cocok — misalnya cadangan dibuat dari PIN lain.
Future<Map<String, dynamic>?> bukaCadanganDenganKunci(
  Map<String, dynamic> amplop,
  List<int> kunci,
) => _dekripsi(amplop, kunci);

/// Membuka amplop terenkripsi dengan [pin].
///
/// Mendukung amplop versi 2 (HKDF dari hash PIN) maupun versi 1 (Argon2id
/// langsung), supaya cadangan lama tetap bisa dipulihkan.
///
/// Mengembalikan `null` bila PIN salah atau amplopnya rusak.
Future<Map<String, dynamic>?> bukaCadangan(
  Map<String, dynamic> amplop,
  String pin,
) async {
  final kdf = amplop['kdf'];
  if (kdf is! Map) return null;

  try {
    final algo = kdf['algo'] as String? ?? algoArgonLangsung;
    final saltTeks = kdf['salt'];
    if (saltTeks is! String) return null;
    final salt = base64.decode(saltTeks);

    final parameter = parameterPinAmplop(amplop);
    if (algo == algoHkdfDariPin) {
      if (parameter == null) return null;
      final kunci = await KunciCadangan.dariPin(
        pin,
        pinSalt: parameter.salt,
        salt: salt,
        memori: parameter.memori,
        iterasi: parameter.iterasi,
        paralel: parameter.paralel,
      );
      return await _dekripsi(amplop, kunci.kunci);
    }

    // Versi 1: kunci = Argon2id(PIN, salt) dipakai langsung.
    final parameterLama = parameterWajar(kdf);
    if (parameterLama == null) return null;
    final kunciLama = await hashPin(
      pin,
      salt,
      parameterLama.memori,
      parameterLama.iterasi,
      parameterLama.paralel,
    );
    return await _dekripsi(amplop, kunciLama);
  } on Object {
    // Termasuk SecretBoxAuthenticationError: PIN salah atau amplop diubah.
    return null;
  }
}

Future<Map<String, dynamic>?> _dekripsi(
  Map<String, dynamic> amplop,
  List<int> kunci,
) async {
  final nonceB64 = amplop['nonce'];
  final isiB64 = amplop['isi'];
  if (nonceB64 is! String || isiB64 is! String) return null;

  try {
    final gabung = base64.decode(isiB64);
    if (gabung.length <= 16) return null;
    final potong = gabung.length - 16;

    final jelas = await AesGcm.with256bits().decrypt(
      SecretBox(
        gabung.sublist(0, potong),
        nonce: base64.decode(nonceB64),
        mac: Mac(gabung.sublist(potong)),
      ),
      secretKey: SecretKey(kunci),
    );

    final data = jsonDecode(utf8.decode(jelas));
    return data is Map<String, dynamic> ? data : null;
  } on Object {
    return null;
  }
}
