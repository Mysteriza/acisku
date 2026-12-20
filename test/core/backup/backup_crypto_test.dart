import 'dart:convert';

import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/crypto/key_manager.dart';
import 'package:flutter_test/flutter_test.dart';

/// The backup payload is AES-256-GCM encrypted with a PIN derived key.
///
/// Test focus: the key can be derived **without asking for the PIN** (from the hash
/// saved), while other devices still require a PIN.
void main() {
  final payload = <String, Object?>{
    'schemaVersion': 4,
    'transactions': [
      {'id': 'tx-1', 'amount': 25000, 'note': 'Ayam Sabana'},
    ],
    'settings': {'theme': 'dark'},
  };

  final pinSalt = randomByte(16);

  Future<List<int>> hashFrom(String pin, [List<int>? salt]) =>
      hashPin(pin, salt ?? pinSalt);

  test('amplop bisa dibuka dengan PIN yang sama', () async {
    final key = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, key);

    expect(backupEncrypted(envelope.cast<String, dynamic>()), isTrue);

    final results = await openBackup(
      envelope.cast<String, dynamic>(),
      '123456',
    );

    expect(results, isNotNull);
    expect(results!['schemaVersion'], 4);
    expect(
      (results['transactions']! as List).first,
      containsPair('note', 'Ayam Sabana'),
    );
    expect(results['settings'], containsPair('theme', 'dark'));
  });

  test('tanpa PIN: key diturunkan dari hash tersimpan', () async {
    // Backing up: PIN hash is already in Keystore, so no dialog.
    final hash = await hashFrom('123456');
    final key = await BackupKey.fromHashPin(hash, pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, key);

    // Recovering on the same device: same hash → same key.
    final keyRepeat = await BackupKey.fromHashPin(
      hash,
      salt: saltEnvelope(envelope.cast<String, dynamic>()),
      pinSalt: pinSalt,
    );
    final content = await openBackupWithKey(
      envelope.cast<String, dynamic>(),
      keyRepeat.key,
    );

    expect(content, isNotNull);
    expect((content!['transactions']! as List), hasLength(1));
  });

  test('hash PIN berbeda tidak bisa membuka amplop', () async {
    final hash = await hashFrom('123456');
    final key = await BackupKey.fromHashPin(hash, pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, key);

    final hashOther = await hashFrom('999999');
    final keyOther = await BackupKey.fromHashPin(
      hashOther,
      salt: saltEnvelope(envelope.cast<String, dynamic>()),
      pinSalt: pinSalt,
    );

    expect(
      await openBackupWithKey(envelope.cast<String, dynamic>(), keyOther.key),
      isNull,
    );
  });

  test('PIN salah tidak bisa membuka amplop', () async {
    final key = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, key);

    expect(
      await openBackup(envelope.cast<String, dynamic>(), '654321'),
      isNull,
    );
  });

  test('isi yang diubah membuat amplop ditolak', () async {
    final key = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, key);

    final content = base64.decode(envelope['content']! as String);
    content[0] = content[0] ^ 0xFF;
    envelope['content'] = base64.encode(content);

    expect(
      await openBackup(envelope.cast<String, dynamic>(), '123456'),
      isNull,
    );
  });

  test('amplop tidak memuat isi cadangan dalam bentuk terbaca', () async {
    final key = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = await wrapBackup(payload, key);
    final text = jsonEncode(envelope);

    expect(text.contains('Ayam Sabana'), isFalse);
    expect(text.contains('dark'), isFalse);
    expect(text.contains('123456'), isFalse);
    expect(envelope['format'], formatBackupEncrypted);
    expect(envelope['version'], versionEnvelope);
    expect((envelope['kdf']! as Map)['algo'], algoHkdfFromPin);
    expect((envelope['kdf']! as Map)['pin_salt'], isNotNull);
  });

  test('amplop versi lama ditolak', () async {
    final key = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = (await wrapBackup(payload, key)).cast<String, dynamic>();
    final oldEnvelope = {...envelope, 'version': 2};

    expect(await openBackup(oldEnvelope, '123456'), isNull);
    expect(await openBackupWithKey(oldEnvelope, key.key), isNull);
  });

  test('cadangan lama tanpa amplop dikenali sebagai teks biasa', () {
    expect(backupEncrypted(payload.cast<String, dynamic>()), isFalse);
  });

  test(
    'perangkat baru mengadopsi PIN dari amplop dalam satu langkah',
    () async {
      // Old cellphones create backups using the PIN hash with the old device's salt.
      final oldKey = await BackupKey.fromPin('123456', pinSalt: pinSalt);
      final envelope = (await wrapBackup(
        payload,
        oldKey,
      )).cast<String, dynamic>();

      // New cellphone: only has an envelope from the server, doesn't have its own PIN.
      final parameter = parameterPinEnvelope(envelope);
      expect(parameter, isNotNull);
      expect(parameter!.salt, pinSalt);

      // The typed PIN is recalculated using the salt + envelope parameters, so
      // The hash is identical to the old cellphone.
      final newHash = await hashPin(
        '123456',
        parameter.salt,
        parameter.memory,
        parameter.iteration,
        parameter.parallel,
      );
      final newKey = await BackupKey.fromHashPin(
        newHash,
        salt: saltEnvelope(envelope),
        pinSalt: parameter.salt,
      );

      final content = await openBackupWithKey(envelope, newKey.key);
      expect(content, isNotNull);
      expect((content!['transactions']! as List), hasLength(1));
    },
  );

  test('parameter KDF ekstrem dari server ditolak', () async {
    // The server holds the envelope, so the numbers should not be taken at face value:
    // giant memory = HP running out of RAM, small memory = cheap PIN hash to guess.
    final key = await BackupKey.fromPin('123456', pinSalt: pinSalt);
    final envelope = (await wrapBackup(payload, key)).cast<String, dynamic>();

    for (final edit in <Map<String, Object?>>[
      {'memory': 4000000, 'iteration': 2, 'parallel': 1},
      {'memory': 16, 'iteration': 2, 'parallel': 1},
      {'memory': 19456, 'iteration': 0, 'parallel': 1},
      {'memory': 19456, 'iteration': 2, 'parallel': 64},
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
