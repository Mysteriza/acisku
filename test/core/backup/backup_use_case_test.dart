import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/backup/backup_use_case.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenFake implements StorageToken {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async => value = newValue;

  @override
  Future<void> delete() async => value = null;
}

void main() {
  late AppDatabase db;
  late BackupUseCase useCase;

  setUp(() {
    db = AppDatabase.memory();
    final remote = BackupRemote(
      client: MockClient((_) async => http.Response('{}', 200)),
      storage: _TokenFake(),
    );
    useCase = BackupUseCase(BackupService(db, remote, SettingsRepository(db)));
  });
  tearDown(() => db.close());

  test('destinasi default cloud dan bisa diganti lokal', () async {
    expect(await useCase.destination(), 'cloud');
    await useCase.setDestination('local');
    expect(await useCase.destination(), 'local');
  });

  test('backupNow lokal tanpa folder memberi galat aman', () async {
    await WalletRepository(db).save(
      name: 'Tunai',
      type: 'cash',
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await useCase.setDestination('local');
    final key = BackupKey(
      key: List<int>.filled(32, 1),
      salt: List<int>.filled(16, 2),
    );
    await expectLater(
      useCase.backupNow(key: key),
      throwsA(isA<LocalBackupFailure>()),
    );
  });
}
