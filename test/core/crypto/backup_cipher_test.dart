import 'dart:typed_data';

import 'package:acisku/core/crypto/backup_cipher.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';

/// Berkas backup adalah satu-satunya jalur keluar data pengguna, jadi
/// formatnya diuji langsung: bolak-balik, passphrase salah, dan berkas rusak.
void main() {
  const passphrase = 'kata sandi cadangan uji';
  const snapshot = {
    'versi': 1,
    'wallets': [
      {'nama': 'Tunai', 'saldo': 125000},
    ],
  };

  late List<int> salt;
  late List<int> kek;
  late Uint8List berkas;

  setUpAll(() async {
    salt = List<int>.generate(16, (i) => i * 3 % 256);
    kek = await BackupCipher.turunanKekPassphrase(passphrase, salt);
    berkas = await BackupCipher.bungkusDenganKek(
      snapshot: snapshot,
      kek: kek,
      salt: salt,
      mode: ModeKunciBackup.passphrase,
    );
  });

  test('berkas yang dibungkus bisa dibuka dengan passphrase yang sama', () async {
    final hasil = await BackupCipher().decrypt(berkas, passphrase: passphrase);

    expect(hasil['versi'], 1);
    expect(hasil['wallets'], isA<List<dynamic>>());
  });

  test('passphrase salah ditolak sebagai kegagalan autentikasi', () async {
    await expectLater(
      BackupCipher().decrypt(berkas, passphrase: 'passphrase keliru'),
      throwsA(isA<BackupAuthException>()),
    );
  });

  test('passphrase kosong ditolak sebelum derivasi kunci', () async {
    await expectLater(
      BackupCipher().decrypt(berkas, passphrase: ''),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('satu bit yang diubah membuat berkas tidak lolos autentikasi', () async {
    final rusak = Uint8List.fromList(berkas);
    rusak[rusak.length - 1] ^= 0x01;

    await expectLater(
      BackupCipher().decrypt(rusak, passphrase: passphrase),
      throwsA(isA<BackupAuthException>()),
    );
  });

  test('berkas terpotong ditolak sebelum didekripsi', () async {
    final potong = berkas.sublist(0, 20);

    await expectLater(
      BackupCipher().decrypt(potong, passphrase: passphrase),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('berkas dengan magic salah dikenali sebagai bukan backup Acisku', () async {
    final asing = Uint8List.fromList(berkas);
    asing[0] = 0x42;

    await expectLater(
      BackupCipher().decrypt(asing, passphrase: passphrase),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('versi berkas yang tidak dikenal ditolak', () async {
    final asing = Uint8List.fromList(berkas);
    asing[4] = 9;

    await expectLater(
      BackupCipher().decrypt(asing, passphrase: passphrase),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('mode kunci yang tidak dikenal ditolak', () async {
    final asing = Uint8List.fromList(berkas);
    asing[5] = 7;

    await expectLater(
      BackupCipher().decrypt(asing, passphrase: passphrase),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('dua berkas untuk isi sama tidak identik karena nonce acak', () async {
    final kedua = await BackupCipher.bungkusDenganKek(
      snapshot: snapshot,
      kek: kek,
      salt: salt,
      mode: ModeKunciBackup.passphrase,
    );

    expect(kedua, isNot(equals(berkas)));
  });
}
