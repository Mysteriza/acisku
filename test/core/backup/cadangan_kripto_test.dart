import 'dart:convert';

import 'package:acisku/core/backup/cadangan_kripto.dart';
import 'package:acisku/core/crypto/key_manager.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

/// Muatan cadangan dienkripsi AES-256-GCM dengan kunci turunan PIN.
///
/// Fokus tes: kunci bisa diturunkan **tanpa menanyakan PIN** (dari hash yang
/// tersimpan), sementara perangkat lain tetap membutuhkan PIN.
void main() {
  final muatan = <String, Object?>{
    'schemaVersion': 2,
    'transactions': [
      {'id': 'tx-1', 'nominal': 25000, 'catatan': 'Ayam Sabana'},
    ],
    'settings': {'tema': 'gelap'},
  };

  final pinSalt = acakByte(16);

  Future<List<int>> hashDari(String pin, [List<int>? salt]) =>
      hashPin(pin, salt ?? pinSalt);

  test('amplop bisa dibuka dengan PIN yang sama', () async {
    final kunci = await KunciCadangan.dariPin('123456', pinSalt: pinSalt);
    final amplop = await bungkusCadangan(muatan, kunci);

    expect(cadanganTerenkripsi(amplop.cast<String, dynamic>()), isTrue);

    final hasil = await bukaCadangan(amplop.cast<String, dynamic>(), '123456');

    expect(hasil, isNotNull);
    expect(hasil!['schemaVersion'], 2);
    expect(
      (hasil['transactions']! as List).first,
      containsPair('catatan', 'Ayam Sabana'),
    );
    expect(hasil['settings'], containsPair('tema', 'gelap'));
  });

  test('tanpa PIN: kunci diturunkan dari hash tersimpan', () async {
    // Mencadangkan: hash PIN sudah ada di Keystore, jadi tidak ada dialog.
    final hash = await hashDari('123456');
    final kunci = await KunciCadangan.dariHashPin(hash, pinSalt: pinSalt);
    final amplop = await bungkusCadangan(muatan, kunci);

    // Memulihkan di perangkat yang sama: hash yang sama → kunci yang sama.
    final kunciUlang = await KunciCadangan.dariHashPin(
      hash,
      salt: saltAmplop(amplop.cast<String, dynamic>()),
      pinSalt: pinSalt,
    );
    final isi = await bukaCadanganDenganKunci(
      amplop.cast<String, dynamic>(),
      kunciUlang.kunci,
    );

    expect(isi, isNotNull);
    expect((isi!['transactions']! as List), hasLength(1));
  });

  test('hash PIN berbeda tidak bisa membuka amplop', () async {
    final hash = await hashDari('123456');
    final kunci = await KunciCadangan.dariHashPin(hash, pinSalt: pinSalt);
    final amplop = await bungkusCadangan(muatan, kunci);

    final hashLain = await hashDari('999999');
    final kunciLain = await KunciCadangan.dariHashPin(
      hashLain,
      salt: saltAmplop(amplop.cast<String, dynamic>()),
      pinSalt: pinSalt,
    );

    expect(
      await bukaCadanganDenganKunci(
        amplop.cast<String, dynamic>(),
        kunciLain.kunci,
      ),
      isNull,
    );
  });

  test('PIN salah tidak bisa membuka amplop', () async {
    final kunci = await KunciCadangan.dariPin('123456', pinSalt: pinSalt);
    final amplop = await bungkusCadangan(muatan, kunci);

    expect(
      await bukaCadangan(amplop.cast<String, dynamic>(), '654321'),
      isNull,
    );
  });

  test('isi yang diubah membuat amplop ditolak', () async {
    final kunci = await KunciCadangan.dariPin('123456', pinSalt: pinSalt);
    final amplop = await bungkusCadangan(muatan, kunci);

    final isi = base64.decode(amplop['isi']! as String);
    isi[0] = isi[0] ^ 0xFF;
    amplop['isi'] = base64.encode(isi);

    expect(
      await bukaCadangan(amplop.cast<String, dynamic>(), '123456'),
      isNull,
    );
  });

  test('amplop tidak memuat isi cadangan dalam bentuk terbaca', () async {
    final kunci = await KunciCadangan.dariPin('123456', pinSalt: pinSalt);
    final amplop = await bungkusCadangan(muatan, kunci);
    final teks = jsonEncode(amplop);

    expect(teks.contains('Ayam Sabana'), isFalse);
    expect(teks.contains('gelap'), isFalse);
    expect(teks.contains('123456'), isFalse);
    expect(amplop['format'], formatCadanganTerenkripsi);
    expect((amplop['kdf']! as Map)['algo'], algoHkdfDariPin);
    expect((amplop['kdf']! as Map)['pin_salt'], isNotNull);
  });

  test('amplop versi 1 (Argon2id langsung) tetap bisa dipulihkan', () async {
    // Meniru cadangan lama: kunci = Argon2id(PIN, salt), tanpa HKDF.
    final salt = acakByte(16);
    final kunciLama = await hashPin('123456', salt);
    final nonce = acakByte(12);
    final kotak = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(muatan)),
      secretKey: SecretKey(kunciLama),
      nonce: nonce,
    );
    final amplop = <String, dynamic>{
      'format': formatCadanganTerenkripsi,
      'versi': 1,
      'kdf': {'algo': algoArgonLangsung, 'salt': base64.encode(salt)},
      'nonce': base64.encode(nonce),
      'isi': base64.encode([...kotak.cipherText, ...kotak.mac.bytes]),
    };

    final hasil = await bukaCadangan(amplop, '123456');

    expect(hasil, isNotNull);
    expect(hasil!['schemaVersion'], 2);
  });

  test('cadangan lama tanpa amplop dikenali sebagai teks biasa', () {
    expect(cadanganTerenkripsi(muatan.cast<String, dynamic>()), isFalse);
  });

  test(
    'perangkat baru mengadopsi PIN dari amplop dalam satu langkah',
    () async {
      // HP lama membuat cadangan memakai hash PIN dengan salt perangkat lama.
      final kunciLama = await KunciCadangan.dariPin('123456', pinSalt: pinSalt);
      final amplop = (await bungkusCadangan(
        muatan,
        kunciLama,
      )).cast<String, dynamic>();

      // HP baru: hanya punya amplop dari server, belum punya PIN sendiri.
      final parameter = parameterPinAmplop(amplop);
      expect(parameter, isNotNull);
      expect(parameter!.salt, pinSalt);

      // PIN yang diketik dihitung ulang memakai salt + parameter amplop, jadi
      // hash-nya identik dengan HP lama.
      final hashBaru = await hashPin(
        '123456',
        parameter.salt,
        parameter.memori,
        parameter.iterasi,
        parameter.paralel,
      );
      final kunciBaru = await KunciCadangan.dariHashPin(
        hashBaru,
        salt: saltAmplop(amplop),
        pinSalt: parameter.salt,
      );

      final isi = await bukaCadanganDenganKunci(amplop, kunciBaru.kunci);
      expect(isi, isNotNull);
      expect((isi!['transactions']! as List), hasLength(1));
    },
  );

  test('amplop versi 1 tidak menawarkan parameter PIN', () async {
    final salt = acakByte(16);
    final kunciLama = await hashPin('123456', salt);
    final nonce = acakByte(12);
    final kotak = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(muatan)),
      secretKey: SecretKey(kunciLama),
      nonce: nonce,
    );
    final amplop = <String, dynamic>{
      'format': formatCadanganTerenkripsi,
      'versi': 1,
      'kdf': {
        'algo': algoArgonLangsung,
        'salt': base64.encode(salt),
        'memori': 19456,
        'iterasi': 2,
        'paralel': 1,
      },
      'nonce': base64.encode(nonce),
      'isi': base64.encode([...kotak.cipherText, ...kotak.mac.bytes]),
    };

    // Salt PIN perangkat asal tidak tercatat, jadi PIN tidak bisa diadopsi;
    // isinya tetap bisa dibuka dengan PIN yang diketik.
    expect(parameterPinAmplop(amplop), isNull);
    expect(await bukaCadangan(amplop, '123456'), isNotNull);
  });

  test('parameter KDF ekstrem dari server ditolak', () async {
    // Server memegang amplop, jadi angkanya tidak boleh dipercaya mentah-mentah:
    // memori raksasa = HP kehabisan RAM, memori kecil = hash PIN murah ditebak.
    final kunci = await KunciCadangan.dariPin('123456', pinSalt: pinSalt);
    final amplop = (await bungkusCadangan(
      muatan,
      kunci,
    )).cast<String, dynamic>();

    for (final ubah in <Map<String, Object?>>[
      {'memori': 4000000, 'iterasi': 2, 'paralel': 1},
      {'memori': 16, 'iterasi': 2, 'paralel': 1},
      {'memori': 19456, 'iterasi': 0, 'paralel': 1},
      {'memori': 19456, 'iterasi': 2, 'paralel': 64},
    ]) {
      final diubah = <String, dynamic>{
        ...amplop,
        'kdf': {...amplop['kdf']! as Map<String, dynamic>, ...ubah},
      };

      expect(parameterPinAmplop(diubah), isNull, reason: '$ubah');
      expect(await bukaCadangan(diubah, '123456'), isNull, reason: '$ubah');
    }
  });
}
