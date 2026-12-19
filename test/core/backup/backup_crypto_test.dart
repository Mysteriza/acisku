import 'dart:convert';

import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/crypto/key_manager.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

/// The backup payload is AES-256-GCM encrypted with a PIN derived key.
///
/// Test focus: the key can be derived **without asking for the PIN** (from the hash
/// saved), while other devices still require a PIN.
void main() {
  final payload = <String, Object?>{
    'schemaVersion': 2,
    'transactions': [
      {'id': 'tx-1', 'nominal': 25000, 'catatan': 'Ayam Sabana'},
    ],
    'settings': {'tema': 'gelap'},
  };

  final pinSalt = randomByte(16);

  Future<List<int>> hashFrom(String pin, [List<int>? salt]) =>
      hashPin(pin, salt ?? pinSalt);

  test('amplop bisa dibuka dengan PIN yang sama', () async {
    final kunci = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, kunci);

    expect(backupEncrypted(envelope.cast<String, dynamic>()), isTrue);

    final results = await openBackup(
      envelope.cast<String, dynamic>(),
      '123456',
    );

    expect(results, isNotNull);
    expect(results!['schemaVersion'], 2);
    expect(
      (results['transactions']! as List).first,
      containsPair('catatan', 'Ayam Sabana'),
    );
    expect(results['settings'], containsPair('tema', 'gelap'));
  });

  test('tanpa PIN: kunci diturunkan dari hash tersimpan', () async {
    // Backing up: PIN hash is already in Keystore, so no dialog.
    final hash = await hashFrom('123456');
    final kunci = await BackupKey.fromHashPin(hash, pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, kunci);

    // Recovering on the same device: same hash → same key.
    final keyRepeat = await BackupKey.fromHashPin(
      hash,
      salt: saltEnvelope(envelope.cast<String, dynamic>()),
      pinSalt: pinSalt,
    );
    final isi = await openBackupWithKey(
      envelope.cast<String, dynamic>(),
      keyRepeat.kunci,
    );

    expect(isi, isNotNull);
    expect((isi!['transactions']! as List), hasLength(1));
  });

  test('hash PIN berbeda tidak bisa membuka amplop', () async {
    final hash = await hashFrom('123456');
    final kunci = await BackupKey.fromHashPin(hash, pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, kunci);

    final hashOther = await hashFrom('999999');
    final keyOther = await BackupKey.fromHashPin(
      hashOther,
      salt: saltEnvelope(envelope.cast<String, dynamic>()),
      pinSalt: pinSalt,
    );

    expect(
      await openBackupWithKey(envelope.cast<String, dynamic>(), keyOther.kunci),
      isNull,
    );
  });

  test('PIN salah tidak bisa membuka amplop', () async {
    final kunci = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, kunci);

    expect(
      await openBackup(envelope.cast<String, dynamic>(), '654321'),
      isNull,
    );
  });

  test('isi yang diubah membuat amplop ditolak', () async {
    final kunci = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, kunci);

    final isi = base64.decode(envelope['isi']! as String);
    isi[0] = isi[0] ^ 0xFF;
    envelope['isi'] = base64.encode(isi);

    expect(
      await openBackup(envelope.cast<String, dynamic>(), '123456'),
      isNull,
    );
  });

  test('amplop tidak memuat isi cadangan dalam bentuk terbaca', () async {
    final kunci = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, kunci);
    final text = jsonEncode(envelope);

    expect(text.contains('Ayam Sabana'), isFalse);
    expect(text.contains('gelap'), isFalse);
    expect(text.contains('123456'), isFalse);
    expect(envelope['format'], formatBackupEncrypted);
    expect((envelope['kdf']! as Map)['algo'], algoHkdfFromPin);
    expect((envelope['kdf']! as Map)['pin_salt'], isNotNull);
  });

  test('amplop versi 1 (Argon2id langsung) tetap bisa dipulihkan', () async {
    // Emulating old backup: key = Argon2id(PIN, salt), no HKDF.
    final salt = randomByte(16);
    final keyLama = await hashPin('123456', salt);
    final nonce = randomByte(12);
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(payload)),
      secretKey: SecretKey(keyLama),
      nonce: nonce,
    );
    final envelope = <String, dynamic>{
      'format': formatBackupEncrypted,
      'versi': 1,
      'kdf': {'algo': algoArgonStraightaway, 'salt': base64.encode(salt)},
      'nonce': base64.encode(nonce),
      'isi': base64.encode([...box.cipherText, ...box.mac.bytes]),
    };

    final results = await openBackup(envelope, '123456');

    expect(results, isNotNull);
    expect(results!['schemaVersion'], 2);
  });

  test('cadangan lama tanpa amplop dikenali sebagai teks biasa', () {
    expect(backupEncrypted(payload.cast<String, dynamic>()), isFalse);
  });

  test(
    'perangkat baru mengadopsi PIN dari amplop dalam satu langkah',
    () async {
      // Old cellphones create backups using the PIN hash with the old device's salt.
      final keyLama = await BackupKey.fromPin('123456', pinSalt: pinSalt);
      final envelope = (await wrapBackup(
        payload,
        keyLama,
      )).cast<String, dynamic>();

      // New cellphone: only has an envelope from the server, doesn't have its own PIN.
      final parameter = parameterPinEnvelope(envelope);
      expect(parameter, isNotNull);
      expect(parameter!.salt, pinSalt);

      // The typed PIN is recalculated using the salt + envelope parameters, so
      // The hash is identical to the old cellphone.
      final hashBaru = await hashPin(
        '123456',
        parameter.salt,
        parameter.memory,
        parameter.iteration,
        parameter.parallel,
      );
      final keyBaru = await BackupKey.fromHashPin(
        hashBaru,
        salt: saltEnvelope(envelope),
        pinSalt: parameter.salt,
      );

      final isi = await openBackupWithKey(envelope, keyBaru.kunci);
      expect(isi, isNotNull);
      expect((isi!['transactions']! as List), hasLength(1));
    },
  );

  test('amplop versi 1 tidak menawarkan parameter PIN', () async {
    final salt = randomByte(16);
    final keyLama = await hashPin('123456', salt);
    final nonce = randomByte(12);
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(payload)),
      secretKey: SecretKey(keyLama),
      nonce: nonce,
    );
    final envelope = <String, dynamic>{
      'format': formatBackupEncrypted,
      'versi': 1,
      'kdf': {
        'algo': algoArgonStraightaway,
        'salt': base64.encode(salt),
        'memori': 19456,
        'iterasi': 2,
        'paralel': 1,
      },
      'nonce': base64.encode(nonce),
      'isi': base64.encode([...box.cipherText, ...box.mac.bytes]),
    };

    // The original device PIN is not recorded, so the PIN cannot be adopted;
    // the contents can still be opened by typing the PIN.
    expect(parameterPinEnvelope(envelope), isNull);
    expect(await openBackup(envelope, '123456'), isNotNull);
  });

  test('parameter KDF ekstrem dari server ditolak', () async {
    // The server holds the envelope, so the numbers should not be taken at face value:
    // giant memory = HP running out of RAM, small memory = cheap PIN hash to guess.
    final kunci = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = (await wrapBackup(payload, kunci)).cast<String, dynamic>();

    for (final edit in <Map<String, Object?>>[
      {'memori': 4000000, 'iterasi': 2, 'paralel': 1},
      {'memori': 16, 'iterasi': 2, 'paralel': 1},
      {'memori': 19456, 'iterasi': 0, 'paralel': 1},
      {'memori': 19456, 'iterasi': 2, 'paralel': 64},
    ]) {
      final edited = <String, dynamic>{
        ...envelope,
        'kdf': {...envelope['kdf']! as Map<String, dynamic>, ...edit},
      };

      expect(parameterPinEnvelope(edited), isNull, reason: '$edit');
      expect(await openBackup(edited, '123456'), isNull, reason: '$edit');
    }
  });
}
