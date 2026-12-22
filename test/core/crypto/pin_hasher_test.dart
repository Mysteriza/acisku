import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:acisku/core/crypto/random.dart';
import 'package:acisku/core/crypto/secure_keys.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// The PIN adopted from the backup envelope must remain verifiable, and
/// the key derived from it must be the same as the original device key.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('PIN hasil adopsi bisa diverifikasi', () async {
    final hasher = PinHasher();
    final salt = randomByte(16);

    await hasher.setPinWithSalt('123456', salt: salt);

    expect(await hasher.isConfigured(), isTrue);
    expect(await hasher.verify('123456'), isTrue);
    expect(await hasher.verify('654321'), isFalse);
  });

  test('parameter Argon2id bukan default_value ikut tersimpan', () async {
    // Without saving parameters, PINs calculated with different settings are not
    // will never match again and the user is locked out of the app.
    final hasher = PinHasher();

    await hasher.setPinWithSalt(
      '123456',
      salt: randomByte(16),
      memory: 8192,
      iteration: 1,
      parallel: 1,
    );

    expect(await hasher.verify('123456'), isTrue);
  });

  test(
    'setelah adopsi, perangkat baru memakai key cadangan yang sama',
    () async {
      final oldPinSalt = randomByte(16);
      final oldKey = await BackupKey.fromPin('123456', pinSalt: oldPinSalt);
      final envelope = (await wrapBackup({
        'schemaVersion': 4,
        'transactions': <Object?>[],
      }, oldKey)).cast<String, dynamic>();

      final parameter = parameterPinEnvelope(envelope);
      expect(parameter, isNotNull);

      // New device restore: PIN is typed once, then saved using salt
      // and parameters of the envelope.
      final hasher = PinHasher();
      await hasher.setPinWithSalt(
        '123456',
        salt: parameter!.salt,
        memory: parameter.memory,
        iteration: parameter.iteration,
        parallel: parameter.parallel,
      );

      // Subsequent restores on this device run without a PIN.
      final material = await hasher.backupMaterial();
      expect(material, isNotNull);
      final keyDevice = await BackupKey.fromHashPin(
        material!.hash,
        salt: saltEnvelope(envelope),
        pinSalt: material.salt,
      );

      expect(await openBackupWithKey(envelope, keyDevice.key), isNotNull);
    },
  );

  group('penguncian PIN dipakai bersama', () {
    test('PIN benar ditolak selama jeda masih berjalan', () async {
      final hasher = PinHasher();
      await hasher.setPinWithSalt('123456', salt: randomByte(16));

      // The breaks are written directly so that the test does not require five times of hashing.
      await const FlutterSecureStorage().write(
        key: SecureKeys.pinLockedUntil,
        value:
            '${DateTime.now().add(const Duration(minutes: 1)).millisecondsSinceEpoch}',
      );

      final results = await hasher.tryPin('123456');

      expect(
        results.suitable,
        isFalse,
        reason: 'jeda harus menang atas PIN benar',
      );
      expect(results.pause, greaterThan(Duration.zero));
    });

    test('PIN salah mencatat kegagalan dan mengembalikan jeda', () async {
      final hasher = PinHasher();
      await hasher.setPinWithSalt('123456', salt: randomByte(16));

      final results = await hasher.tryPin('000000');

      expect(results.suitable, isFalse);
      expect(
        await const FlutterSecureStorage().read(
          key: SecureKeys.pinFailedConsecutively,
        ),
        '1',
      );
    });

    test('note penguncian rusak diperlakukan sebagai terkunci', () async {
      final hasher = PinHasher();
      await hasher.setPinWithSalt('123456', salt: randomByte(16));
      await const FlutterSecureStorage().write(
        key: SecureKeys.pinLockedUntil,
        value: 'bukan-angka',
      );

      final results = await hasher.tryPin('123456');

      expect(
        results.suitable,
        isFalse,
        reason: 'keadaan rusak tidak boleh membuka',
      );
      expect(results.pause, greaterThan(Duration.zero));
    });
  });
}
