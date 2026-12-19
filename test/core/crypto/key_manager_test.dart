import 'package:acisku/core/crypto/key_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pragma key dibungkus string berkutip berisi literal hex', () {
    const hex =
        'a1b2c3d4e5f60718293a4b5c6d7e8f90112233445566778899aabbccddeeff00';
    expect(formatPragmaKey(hex), '"x\'$hex\'"');
  });

  test('pragma key tidak pernah mengirim blob literal tanpa kutip', () {
    final nilai = formatPragmaKey('00ff');
    expect(nilai.startsWith('"'), isTrue);
    expect(nilai.endsWith('"'), isTrue);
    expect(nilai.contains("x'00ff'"), isTrue);
  });

  test('acakHex menghasilkan panjang dua kali jumlah byte', () {
    expect(randomHex(32).length, 64);
    expect(randomHex(16).length, 32);
  });

  test('acakHex berbeda setiap pemanggilan', () {
    expect(randomHex(32), isNot(randomHex(32)));
  });
}
