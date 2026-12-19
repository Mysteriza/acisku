import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository repo;

  setUp(() {
    db = AppDatabase.memori();
    repo = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('sembunyikan saldo bertahan setelah dibaca ulang', () async {
    expect(await repo.saldoTersembunyi(), isFalse);

    await repo.setSaldoTersembunyi(true);

    // Instance baru meniru aplikasi yang dibuka ulang: nilainya harus tetap.
    expect(await SettingsRepository(db).saldoTersembunyi(), isTrue);

    await repo.setSaldoTersembunyi(false);
    expect(await SettingsRepository(db).saldoTersembunyi(), isFalse);
  });

  test(
    'pilihan hitung target di Total Saldo bertahan dan bawaan menyala',
    () async {
      expect(await repo.sertakanTargetDiTotal(), isTrue);

      await repo.setSertakanTargetDiTotal(false);
      expect(await SettingsRepository(db).sertakanTargetDiTotal(), isFalse);

      await repo.setSertakanTargetDiTotal(true);
      expect(await SettingsRepository(db).sertakanTargetDiTotal(), isTrue);
    },
  );
}
