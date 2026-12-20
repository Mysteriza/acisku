import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('sembunyikan saldo bertahan setelah dibaca ulang', () async {
    expect(await repo.balanceHidden(), isFalse);

    await repo.setBalanceHidden(true);

    // The new instance mimics a reopened application: the values must remain.
    expect(await SettingsRepository(db).balanceHidden(), isTrue);

    await repo.setBalanceHidden(false);
    expect(await SettingsRepository(db).balanceHidden(), isFalse);
  });

  test(
    'pilihan hitung target di Total Saldo bertahan dan default_value menyala',
    () async {
      expect(await repo.includeTargetsInTotal(), isTrue);

      await repo.setIncludeTargetsInTotal(false);
      expect(await SettingsRepository(db).includeTargetsInTotal(), isFalse);

      await repo.setIncludeTargetsInTotal(true);
      expect(await SettingsRepository(db).includeTargetsInTotal(), isTrue);
    },
  );
}
