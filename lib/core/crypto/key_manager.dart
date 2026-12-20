import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The name of the key in secure storage. The secret value never enters the database.
abstract final class SecureKeys {
  static const String keyDatabase = 'db_key_v1';
  static const String pinHash = 'pin_hash_v1';
  static const String pinSalt = 'pin_salt_v1';

  /// The Argon2id parameter used to calculate [pinHash], is written as
  /// `memori,iterasi,paralel`.
  ///
  /// Saved because the PIN can be adopted from a spare envelope with parameters
  /// different from this version of the application. Without this value, PIN recovery results
  /// cannot be verified and the user is locked out of the application itself.
  static const String pinParam = 'pin_param_v1';

  static const String keyAi = 'gemini_api_key_v1';
  static const String pinFailedConsecutively = 'pin_failed_v1';
  static const String pinLockedUntil = 'pin_locked_until_v1';
}

/// Manage database keys stored in Android Keystore.
class KeyManager {
  KeyManager({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  /// 32 byte database key in hex form, created once during installation.
  Future<String> keyDatabase() async {
    final saved = await _storage.read(key: SecureKeys.keyDatabase);
    if (saved != null && saved.length == 64) return saved;

    final fresh = randomHex(32);
    await _storage.write(key: SecureKeys.keyDatabase, value: fresh);
    return fresh;
  }

  /// Accepted form `PRAGMA key`. Raw key circumvents PBKDF2 SQLCipher
  /// because this key is fully random, not a human passphrase.
  ///
  /// The value must be a quoted *string* containing the literal `x'…'`.
  /// Writing `PRAGMA key = x'…'` without quotes produces a syntax error because
  /// pragma does not accept blob literals.
  Future<String> pragmaKey() async => formatPragmaKey(await keyDatabase());

  Future<bool> deleteKeyDatabase() async {
    await _storage.delete(key: SecureKeys.keyDatabase);
    return true;
  }
}

/// Cryptographic random bytes in hex form.
String randomHex(int lengthByte) {
  final random = Random.secure();
  final byte = List<int>.generate(lengthByte, (_) => random.nextInt(256));
  return byte.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Cryptographic random bytes.
List<int> randomByte(int length) {
  final random = Random.secure();
  return List<int>.generate(length, (_) => random.nextInt(256));
}

/// Wraps the hex key into a valid `PRAGMA key` value.
///
/// The output is of the form `"x'hex'"`, which is a quoted string containing hex literals.
/// Separated from [KeyManager] so the format can be tested without secure storage.
String formatPragmaKey(String hex) => '"x\'$hex\'"';
