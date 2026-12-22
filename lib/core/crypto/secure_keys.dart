/// The name of the key in secure storage. The secret value never enters the database.
abstract final class SecureKeys {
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
