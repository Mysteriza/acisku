import 'dart:math';

/// Cryptographic random bytes.
List<int> randomByte(int length) {
  final random = Random.secure();
  return List<int>.generate(length, (_) => random.nextInt(256));
}
