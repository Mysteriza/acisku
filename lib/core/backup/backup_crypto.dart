import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../crypto/key_manager.dart';

/// A backup load marker that has been encrypted by the application.
const String formatBackupEncrypted = 'acisku-cadangan-terenkripsi';

/// Encrypted envelope version. Increased when the envelope arrangement changes.
///
/// Version 1: key = Argon2id(PIN, salt) is used directly.
/// Version 2: key = HKDF(Argon2id(PIN, pin_salt)), so that device
/// already holding the PIN hash can encrypt **without asking for the PIN again**.
const int versionEnvelope = 2;

/// KDF algorithm written on the envelope.
const String algoArgonStraightaway = 'argon2id';
const String algoHkdfFromPin = 'hkdf-sha256';

/// Argon2id parameter to derive key from PIN.
///
/// Same as PIN hash parameters: 19 MiB, 2 iterations. Quite expensive for
/// resists guessing the PIN from the backup file, but still under half a second
/// on feature phones.
const int _memoryArgon = 19456;
const int _iterationArgon = 2;
const int _parallelArgon = 1;

/// HKDF Info, separates the use of this key from other uses.
const String _infoHkdf = 'acisku-cadangan-v2';

/// KDF parameter limits that are still accepted from the envelope.
///
/// The server stores the envelopes, so the numbers should not be trusted at face value:
/// The giant `memori` consumes HP RAM during recovery, while the value is too
/// small makes the PIN hash cheap and predictable.
const int _memoryMinimum = 8192;
const int _memoryMaximum = 65536;
const int _iterationMaximum = 10;
const int _parallelMaximum = 4;

/// The backup key along with the parameters used derives it.
///
/// [salt] is also stored in the envelope so that other devices can retrieve the key
/// the same. [pinSalt] is the salt PIN of the device creating the backup; just
/// is in the version 2 envelope and is used by another device to recalculate
/// PIN hash of the PIN the user typed.
class BackupKey {
  const BackupKey({
    required this.kunci,
    required this.salt,
    this.pinSalt,
    this.algo = algoHkdfFromPin,
    this.memory = _memoryArgon,
    this.iteration = _iterationArgon,
    this.parallel = _parallelArgon,
  });

  final List<int> kunci;
  final List<int> salt;
  final List<int>? pinSalt;
  final String algo;
  final int memory;
  final int iteration;
  final int parallel;

  /// Derives the key from the PIN hash already stored in the Android Keystore.
  ///
  /// This is the main path when backing up: the application has already proven identity
  /// user when opened (PIN or fingerprint), so a PIN is not necessary
  /// asked again and no Argon2id to run — HKDF only
  /// it takes microseconds.
  static Future<BackupKey> fromHashPin(
    List<int> hashPin, {
    List<int>? salt,
    List<int>? pinSalt,
    int memory = _memoryArgon,
    int iteration = _iterationArgon,
    int parallel = _parallelArgon,
  }) async {
    final saltValue = salt ?? randomByte(16);
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derivative = await hkdf.deriveKey(
      secretKey: SecretKey(hashPin),
      nonce: saltValue,
      info: utf8.encode(_infoHkdf),
    );

    return BackupKey(
      kunci: await derivative.extractBytes(),
      salt: saltValue,
      pinSalt: pinSalt,
      algo: algoHkdfFromPin,
      memory: memory,
      iteration: iteration,
      parallel: parallel,
    );
  }

  /// Derives the key from the user typed PIN (recovery path).
  ///
  /// [pinSalt] required: it is the salt PIN of the original device, which is also stored in
  /// envelope. The result is the same as [fromHashPin] because the PIN hashes are identical.
  static Future<BackupKey> fromPin(
    String pin, {
    required List<int> pinSalt,
    List<int>? salt,
    int memory = _memoryArgon,
    int iteration = _iterationArgon,
    int parallel = _parallelArgon,
  }) async {
    final hash = await hashPin(pin, pinSalt, memory, iteration, parallel);
    return fromHashPin(
      hash,
      salt: salt,
      pinSalt: pinSalt,
      memory: memory,
      iteration: iteration,
      parallel: parallel,
    );
  }
}

/// Argon2id for PIN → 32 bytes. Shared by PIN hash and backup.
Future<List<int>> hashPin(
  String pin,
  List<int> salt, [
  int memory = _memoryArgon,
  int iteration = _iterationArgon,
  int parallel = _parallelArgon,
]) async {
  final argon = Argon2id(
    memory: memory,
    iterations: iteration,
    parallelism: parallel,
    hashLength: 32,
  );
  final derivative = await argon.deriveKeyFromPassword(
    password: pin,
    nonce: salt,
  );
  return derivative.extractBytes();
}

/// Wraps the backup payload into an AES-256-GCM encrypted envelope.
///
/// The PIN was never sent; What was stored in the envelope was only salt and
/// KDF parameters. Without the correct PIN, the contents of the backup cannot be opened — even
/// by the server that stores it.
Future<Map<String, Object?>> wrapBackup(
  Map<String, Object?> payload,
  BackupKey kunci,
) async {
  final algo = AesGcm.with256bits();
  final nonce = randomByte(12);
  final box = await algo.encrypt(
    utf8.encode(jsonEncode(payload)),
    secretKey: SecretKey(kunci.kunci),
    nonce: nonce,
  );

  // AES-GCM in `cryptography` separates tags; combined so that the format is the same
  // with GCM in general (ciphertext followed by a 16 byte tag).
  final isi = <int>[...box.cipherText, ...box.mac.bytes];

  return {
    'format': formatBackupEncrypted,
    'versi': versionEnvelope,
    'kdf': {
      'algo': kunci.algo,
      'salt': base64.encode(kunci.salt),
      if (kunci.pinSalt != null) 'pin_salt': base64.encode(kunci.pinSalt!),
      'memori': kunci.memory,
      'iterasi': kunci.iteration,
      'paralel': kunci.parallel,
    },
    'nonce': base64.encode(nonce),
    'isi': base64.encode(isi),
  };
}

/// `true` if [payload] is in the form of an encrypted envelope.
bool backupEncrypted(Map<String, dynamic> payload) =>
    payload['format'] == formatBackupEncrypted;

/// Salt the original device PIN recorded on the envelope, if any.
///
/// Used to decide whether the device can open backups without
/// asks for a PIN (the salt is the same as the local PIN salt).
List<int>? pinSaltEnvelope(Map<String, dynamic> envelope) {
  final kdf = envelope['kdf'];
  if (kdf is! Map) return null;
  final text = kdf['pin_salt'];
  if (text is! String) return null;
  try {
    return base64.decode(text);
  } on FormatException {
    return null;
  }
}

/// Salt PIN and Argon2id parameters recorded in version 2 envelope.
///
/// Used new device when restoring: PIN hash is recalculated using
/// these values, so that the new device holds a hash that is **exactly the same**
/// with a backup device. After that the new device can
/// backup and restore without asking for the PIN again.
typedef ParameterPin = ({
  List<int> salt,
  int memory,
  int iteration,
  int parallel,
});

/// [ParameterPin] of the envelope, or `null` if the envelope does not contain it
/// (old backup without envelope, or envelope version 1).
///
/// Unreasonable parameters are rejected, not used: the server is a party
/// that holds the envelope, so the value inside should not be trusted as such
/// just. The giant `memori` will consume the device's RAM during recovery, and
/// `memori`/`iterasi` which is too small makes the PIN hash cheap and predictable.
ParameterPin? parameterPinEnvelope(Map<String, dynamic> envelope) {
  final kdf = envelope['kdf'];
  if (kdf is! Map) return null;
  if ((kdf['algo'] as String?) != algoHkdfFromPin) return null;

  final salt = pinSaltEnvelope(envelope);
  if (salt == null || salt.length < 8) return null;

  final parameter = parameterReasonable(kdf);
  if (parameter == null) return null;

  return (
    salt: salt,
    memory: parameter.memory,
    iteration: parameter.iteration,
    parallel: parameter.parallel,
  );
}

/// KDF parameters of the envelope, or `null` if outside accepted limits.
({int memory, int iteration, int parallel})? parameterReasonable(Map kdf) {
  final memory = (kdf['memori'] as num?)?.toInt() ?? _memoryArgon;
  final iteration = (kdf['iterasi'] as num?)?.toInt() ?? _iterationArgon;
  final parallel = (kdf['paralel'] as num?)?.toInt() ?? _parallelArgon;

  final reasonable =
      memory >= _memoryMinimum &&
      memory <= _memoryMaximum &&
      iteration >= 1 &&
      iteration <= _iterationMaximum &&
      parallel >= 1 &&
      parallel <= _parallelMaximum;
  if (!reasonable) return null;

  return (memory: memory, iteration: iteration, parallel: parallel);
}

/// Backup salt (not PIN salt) recorded on the envelope.
///
/// Must be used when re-lowering the key: without this salt the key is different.
List<int>? saltEnvelope(Map<String, dynamic> envelope) {
  final kdf = envelope['kdf'];
  if (kdf is! Map) return null;
  final text = kdf['salt'];
  if (text is! String) return null;
  try {
    return base64.decode(text);
  } on FormatException {
    return null;
  }
}

/// Open the envelope with the lowered key (no PIN).
///
/// `null` means the key doesn't match — i.e. a backup was made from another PIN.
Future<Map<String, dynamic>?> openBackupWithKey(
  Map<String, dynamic> envelope,
  List<int> kunci,
) => _decryption(envelope, kunci);

/// Open the encrypted envelope with [pin].
///
/// Supports both version 2 (HKDF of PIN hash) and version 1 (Argon2id
/// directly), so that old backups can still be restored.
///
/// Returns `null` if the PIN is incorrect or the envelope is damaged.
Future<Map<String, dynamic>?> openBackup(
  Map<String, dynamic> envelope,
  String pin,
) async {
  final kdf = envelope['kdf'];
  if (kdf is! Map) return null;

  try {
    final algo = kdf['algo'] as String? ?? algoArgonStraightaway;
    final saltText = kdf['salt'];
    if (saltText is! String) return null;
    final salt = base64.decode(saltText);

    final parameter = parameterPinEnvelope(envelope);
    if (algo == algoHkdfFromPin) {
      if (parameter == null) return null;
      final kunci = await BackupKey.fromPin(
        pin,
        pinSalt: parameter.salt,
        salt: salt,
        memory: parameter.memory,
        iteration: parameter.iteration,
        parallel: parameter.parallel,
      );
      return await _decryption(envelope, kunci.kunci);
    }

    // Version 1: key = Argon2id(PIN, salt) is used directly.
    final parameterLama = parameterReasonable(kdf);
    if (parameterLama == null) return null;
    final keyLama = await hashPin(
      pin,
      salt,
      parameterLama.memory,
      parameterLama.iteration,
      parameterLama.parallel,
    );
    return await _decryption(envelope, keyLama);
  } on Object {
    // Includes SecretBoxAuthenticationError: Incorrect PIN or envelope changed.
    return null;
  }
}

Future<Map<String, dynamic>?> _decryption(
  Map<String, dynamic> envelope,
  List<int> kunci,
) async {
  final nonceB64 = envelope['nonce'];
  final isiB64 = envelope['isi'];
  if (nonceB64 is! String || isiB64 is! String) return null;

  try {
    final join = base64.decode(isiB64);
    if (join.length <= 16) return null;
    final potong = join.length - 16;

    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(
        join.sublist(0, potong),
        nonce: base64.decode(nonceB64),
        mac: Mac(join.sublist(potong)),
      ),
      secretKey: SecretKey(kunci),
    );

    final data = jsonDecode(utf8.decode(clear));
    return data is Map<String, dynamic> ? data : null;
  } on Object {
    return null;
  }
}
