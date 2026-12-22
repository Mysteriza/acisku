import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'random.dart';
import 'secure_keys.dart';

/// Results of one PIN attempt.
class ResultsTryPin {
  const ResultsTryPin({required this.suitable, this.pause = Duration.zero});

  final bool suitable;

  /// The pause that occurs after this attempt, either due to a new incorrect PIN
  /// noted or because the previous attempt was still locked.
  final Duration pause;
}

/// The PIN is stored as an Argon2id hash. Random salt per installation.///
/// Parameters follow OWASP recommendations for Argon2id: 19 MiB memory,
/// 2 iterations, parallelism 1. Higher values will slow down the opening
/// applications on mid-range devices without any real benefit, due to database locks
/// itself is protected by Android Keystore.
class PinHasher {
  PinHasher({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static final Argon2id _argon = Argon2id(
    memory: 19456,
    iterations: 2,
    parallelism: 1,
    hashLength: 32,
  );

  /// The default Argon2id parameter, used when the device has not logged anything.
  static const int _memoryDefault = 19456;
  static const int _iterationDefault = 2;
  static const int _parallelDefault = 1;

  /// The pause is used if the locking note is present but not readable.
  static const Duration _pauseBroken = Duration(seconds: 30);

  /// Pre-English storage keys, read once and migrated to the current keys.
  static const String _legacyPinFailedKey = 'pin_gagal_v1';
  static const String _legacyPinLockedKey = 'pin_terkunci_v1';

  Future<String?> _readMigrated(String key, String legacyKey) async {
    final value = await _storage.read(key: key);
    if (value != null) return value;
    final legacy = await _storage.read(key: legacyKey);
    if (legacy == null) return null;
    await _storage.write(key: key, value: legacy);
    try {
      await _storage.delete(key: legacyKey);
    } on Object {
      // The value is already migrated to the current key.
    }
    return legacy;
  }

  Future<bool> isConfigured() async {
    final hash = await _storage.read(key: SecureKeys.pinHash);
    return hash != null && hash.isNotEmpty;
  }

  /// Hash and salt the stored PIN, or `null` if the PIN is not used.
  ///
  /// Used to lower the backup key: the user has opened the application (PIN
  /// or fingerprint), so backing up doesn't require asking for the PIN again. Hash
  /// This itself never leaves the device.
  Future<({List<int> hash, List<int> salt})?> backupMaterial() async {
    final hashB64 = await _storage.read(key: SecureKeys.pinHash);
    final saltB64 = await _storage.read(key: SecureKeys.pinSalt);
    if (hashB64 == null || saltB64 == null) return null;

    try {
      return (hash: base64.decode(hashB64), salt: base64.decode(saltB64));
    } on FormatException {
      return null;
    }
  }

  Future<void> setPin(String pin) async {
    await setPinWithSalt(pin, salt: randomByte(16));
  }

  /// Saves [pin] with a specific salt and Argon2id parameters.
  ///
  /// Used when restoring a backup on a new device: salt and parameters
  /// taken from a spare envelope, so that the PIN hashes on these devices are identical
  /// with the hash used to create that backup. As a result the spare key
  /// This device is the same as the original backup key — both backup and
  /// next restore no need to ask PIN again.
  Future<void> setPinWithSalt(
    String pin, {
    required List<int> salt,
    int memory = _memoryDefault,
    int iteration = _iterationDefault,
    int parallel = _parallelDefault,
  }) async {
    final hash = await _compute(pin, salt, memory, iteration, parallel);
    await _storage.write(key: SecureKeys.pinSalt, value: base64.encode(salt));
    await _storage.write(
      key: SecureKeys.pinParam,
      value: '$memory,$iteration,$parallel',
    );
    await _storage.write(key: SecureKeys.pinHash, value: base64.encode(hash));
  }

  Future<bool> verify(String pin) async {
    final saltB64 = await _storage.read(key: SecureKeys.pinSalt);
    final hashB64 = await _storage.read(key: SecureKeys.pinHash);
    if (saltB64 == null || hashB64 == null) return false;

    final parameter = await _readParameter();
    final results = await _compute(
      pin,
      base64.decode(saltB64),
      parameter.memory,
      parameter.iteration,
      parameter.parallel,
    );
    return constantTimeEquals(results, base64.decode(hashB64));
  }

  Future<void> delete() async {
    await _storage.delete(key: SecureKeys.pinSalt);
    await _storage.delete(key: SecureKeys.pinHash);
    await _storage.delete(key: SecureKeys.pinParam);
    await _storage.delete(key: SecureKeys.pinFailedConsecutively);
    await _storage.delete(key: SecureKeys.pinLockedUntil);
    await _deleteLegacyState();
  }

  /// Logs failed PIN attempts and restores the delay time in
  /// sec. 0 means you can try again soon.
  Future<int> recordFailed() async {
    final text = await _readMigrated(
      SecureKeys.pinFailedConsecutively,
      _legacyPinFailedKey,
    );
    final amount = (int.tryParse(text ?? '') ?? 0) + 1;

    final pause = switch (amount) {
      < 5 => 0,
      < 10 => 30,
      < 15 => 300,
      _ => 900,
    };

    await _storage.write(
      key: SecureKeys.pinFailedConsecutively,
      value: '$amount',
    );
    if (pause > 0) {
      final until = DateTime.now()
          .add(Duration(seconds: pause))
          .millisecondsSinceEpoch;
      await _storage.write(key: SecureKeys.pinLockedUntil, value: '$until');
    }
    return pause;
  }

  /// The remaining time before the PIN can be tried again.
  Future<Duration> remainingLocked() async {
    final text = await _readMigrated(
      SecureKeys.pinLockedUntil,
      _legacyPinLockedKey,
    );
    if (text == null) return Duration.zero;
    final until = int.tryParse(text);
    // Corrupted values are treated as still locked, not as free:
    // unreadable conditions should not open the way to guessing the PIN.
    if (until == null) return _pauseBroken;
    final remaining = DateTime.fromMillisecondsSinceEpoch(until)
        .difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// One PIN attempt via the same lock for all screens.
  ///
  /// [verify] only checks the correctness of the PIN. Any caller who forgets to read
  /// [remainLocked] and logging failure via [recordFailure] will unlock
  /// endless avenues of guessing — that's what used to happen in show dialogue
  /// secret. Therefore the path that the UI uses is this method, right
  /// [verify].
  Future<ResultsTryPin> tryPin(String pin) async {
    final remaining = await remainingLocked();
    if (remaining > Duration.zero) {
      return ResultsTryPin(suitable: false, pause: remaining);
    }
    final suitable = await verify(pin);
    if (suitable) {
      await resetFailed();
      return const ResultsTryPin(suitable: true);
    }
    final second = await recordFailed();
    return ResultsTryPin(suitable: false, pause: Duration(seconds: second));
  }

  Future<void> resetFailed() async {
    await _storage.delete(key: SecureKeys.pinFailedConsecutively);
    await _storage.delete(key: SecureKeys.pinLockedUntil);
    await _deleteLegacyState();
  }

  Future<void> _deleteLegacyState() async {
    try {
      await _storage.delete(key: _legacyPinFailedKey);
      await _storage.delete(key: _legacyPinLockedKey);
    } on Object {
      // Legacy failure notes are no longer read once current state exists.
    }
  }

  Future<List<int>> _compute(
    String pin,
    List<int> salt, [
    int memory = _memoryDefault,
    int iteration = _iterationDefault,
    int parallel = _parallelDefault,
  ]) async {
    final argon =
        memory == _memoryDefault &&
            iteration == _iterationDefault &&
            parallel == _parallelDefault
        ? _argon
        : Argon2id(
            memory: memory,
            iterations: iteration,
            parallelism: parallel,
            hashLength: 32,
          );
    final key = await argon.deriveKeyFromPassword(password: pin, nonce: salt);
    return key.extractBytes();
  }

  /// Argon2id parameters used to hash the stored PIN.
  Future<({int memory, int iteration, int parallel})> _readParameter() async {
    final text = await _storage.read(key: SecureKeys.pinParam);
    final part = text?.split(',');
    if (part == null || part.length != 3) {
      return (
        memory: _memoryDefault,
        iteration: _iterationDefault,
        parallel: _parallelDefault,
      );
    }

    return (
      memory: int.tryParse(part[0]) ?? _memoryDefault,
      iteration: int.tryParse(part[1]) ?? _iterationDefault,
      parallel: int.tryParse(part[2]) ?? _parallelDefault,
    );
  }
}

/// A comparison that does not leak match length through execution time.
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var different = 0;
  for (var i = 0; i < a.length; i++) {
    different |= a[i] ^ b[i];
  }
  return different == 0;
}
