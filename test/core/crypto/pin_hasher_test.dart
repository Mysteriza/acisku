import 'package:acisku/core/backup/cadangan_kripto.dart';
import 'package:acisku/core/crypto/key_manager.dart';
import 'package:acisku/core/crypto/pin_hasher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// PIN yang diadopsi dari amplop cadangan harus tetap bisa diverifikasi, dan
/// kunci yang diturunkan darinya harus sama dengan kunci perangkat asal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('PIN hasil adopsi bisa diverifikasi', () async {
    final hasher = PinHasher();
    final salt = acakByte(16);

    await hasher.setPinDenganSalt('123456', salt: salt);

    expect(await hasher.sudahDiatur(), isTrue);
    expect(await hasher.verify('123456'), isTrue);
    expect(await hasher.verify('654321'), isFalse);
  });

  test('parameter Argon2id bukan bawaan ikut tersimpan', () async {
    // Tanpa menyimpan parameter, PIN yang dihitung dengan setelan berbeda tidak
    // akan pernah cocok lagi dan pengguna terkunci di luar aplikasinya.
    final hasher = PinHasher();

    await hasher.setPinDenganSalt(
      '123456',
      salt: acakByte(16),
      memori: 8192,
      iterasi: 1,
      paralel: 1,
    );

    expect(await hasher.verify('123456'), isTrue);
  });

  test('setelah adopsi, perangkat baru memakai kunci cadangan yang sama', () async {
    final pinSaltLama = acakByte(16);
    final kunciLama = await KunciCadangan.dariPin(
      '123456',
      pinSalt: pinSaltLama,
    );
    final amplop = (await bungkusCadangan({
      'schemaVersion': 2,
      'transactions': <Object?>[],
    }, kunciLama)).cast<String, dynamic>();

    final parameter = parameterPinAmplop(amplop);
    expect(parameter, isNotNull);

    // Perangkat baru memulihkan: PIN diketik sekali, lalu disimpan memakai salt
    // dan parameter dari amplop.
    final hasher = PinHasher();
    await hasher.setPinDenganSalt(
      '123456',
      salt: parameter!.salt,
      memori: parameter.memori,
      iterasi: parameter.iterasi,
      paralel: parameter.paralel,
    );

    // Pemulihan berikutnya di perangkat ini berjalan tanpa PIN.
    final bahan = await hasher.bahanCadangan();
    expect(bahan, isNotNull);
    final kunciPerangkat = await KunciCadangan.dariHashPin(
      bahan!.hash,
      salt: saltAmplop(amplop),
      pinSalt: bahan.salt,
    );

    expect(
      await bukaCadanganDenganKunci(amplop, kunciPerangkat.kunci),
      isNotNull,
    );
  });

  group('penguncian PIN dipakai bersama', () {
    test('PIN benar ditolak selama jeda masih berjalan', () async {
      final hasher = PinHasher();
      await hasher.setPinDenganSalt('123456', salt: acakByte(16));

      // Jeda ditulis langsung supaya pengujian tidak perlu lima kali hashing.
      await const FlutterSecureStorage().write(
        key: KunciAman.pinTerkunciSampai,
        value:
            '${DateTime.now().add(const Duration(minutes: 1)).millisecondsSinceEpoch}',
      );

      final hasil = await hasher.cobaPin('123456');

      expect(hasil.cocok, isFalse, reason: 'jeda harus menang atas PIN benar');
      expect(hasil.jeda, greaterThan(Duration.zero));
    });

    test('PIN salah mencatat kegagalan dan mengembalikan jeda', () async {
      final hasher = PinHasher();
      await hasher.setPinDenganSalt('123456', salt: acakByte(16));

      final hasil = await hasher.cobaPin('000000');

      expect(hasil.cocok, isFalse);
      expect(
        await const FlutterSecureStorage().read(
          key: KunciAman.pinGagalBerturut,
        ),
        '1',
      );
    });

    test('catatan penguncian rusak diperlakukan sebagai terkunci', () async {
      final hasher = PinHasher();
      await hasher.setPinDenganSalt('123456', salt: acakByte(16));
      await const FlutterSecureStorage().write(
        key: KunciAman.pinTerkunciSampai,
        value: 'bukan-angka',
      );

      final hasil = await hasher.cobaPin('123456');

      expect(hasil.cocok, isFalse, reason: 'keadaan rusak tidak boleh membuka');
      expect(hasil.jeda, greaterThan(Duration.zero));
    });
  });
}
