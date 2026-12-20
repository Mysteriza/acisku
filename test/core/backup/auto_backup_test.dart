import 'package:acisku/core/backup/auto_backup.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenUji implements StorageToken {
  @override
  Future<String?> read() async => 'token-uji';

  @override
  Future<void> write(String value) async {}

  @override
  Future<void> delete() async {}
}

/// Counts the number of times a service is actually requested to work.
class _ServiceCompute extends BackupService {
  _ServiceCompute(super.db, super.remote, super.settings);

  int amountCall = 0;
  bool haveThetoken = false;
  bool throwing = false;

  @override
  Future<bool> haveToken() async {
    amountCall++;
    if (throwing) throw StateError('jaringan mati');
    return haveThetoken;
  }
}

void main() {
  late AppDatabase db;
  late _ServiceCompute service;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.memory();
    service = _ServiceCompute(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        storage: _TokenUji(),
      ),
      SettingsRepository(db),
    );
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => db),
        backupServiceProvider.overrideWith((ref) async => service),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    db.close();
  });

  /// One new instance = one app open.
  BackupAutomatically fresh() => BackupAutomatically(container.read(_refUji));

  test('hanya berjalan sekali per pembukaan aplikasi', () async {
    final automatically = fresh();

    await automatically.runOnce();
    await automatically.runOnce();

    expect(service.amountCall, 1);
  });

  test('pembukaan berikutnya mendapat kesempatan baru', () async {
    await fresh().runOnce();
    await fresh().runOnce();

    expect(service.amountCall, 2);
  });

  test('tanpa token dilewati tanpa suara', () async {
    expect(await fresh().run(), isFalse);
    expect(service.amountCall, 1);
  });

  test('kegagalan jaringan tidak dilempar ke pemanggil', () async {
    service.throwing = true;

    // Applications should not fail just because a backup was not sent.
    expect(await fresh().run(), isFalse);
  });
}

/// Access real `Ref` from the container without exposing its implementation.
final _refUji = Provider<Ref>((ref) => ref);
