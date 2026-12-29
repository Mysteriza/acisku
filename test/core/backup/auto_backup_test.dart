import 'package:acisku/core/backup/auto_backup.dart';
import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/network/connectivity_service.dart';
import 'package:acisku/core/providers.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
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

class _RecordingService extends BackupService {
  _RecordingService(super.db, super.remote, super.settings);

  int backupCalls = 0;
  int localBackupCalls = 0;
  int tokenCalls = 0;
  int transientFailures = 0;
  int permanentFailures = 0;
  bool haveTokenValue = true;
  DateTime? lastBackup;
  DateTime? lastBackupLocal;
  String destinationValue = 'cloud';
  bool localFolderConfigured = true;

  @override
  Future<String> destination() async => destinationValue;

  @override
  Future<String?> localFolder() async =>
      localFolderConfigured ? 'content://acisku/tree/folder' : null;

  @override
  Future<DateTime?> lastBackedUpLocal() async => lastBackupLocal;

  @override
  Future<ResultsBackup> backupLocal({required BackupKey key}) async {
    localBackupCalls++;
    if (transientFailures > 0) {
      transientFailures--;
      throw const RemoteBackupFailure('Jaringan terputus.');
    }
    final now = DateTime.now();
    lastBackupLocal = now;
    return ResultsBackup(
      status: StatusBackup.sent,
      amountTransaction: 1,
      time: now,
    );
  }

  @override
  Future<bool> haveToken() async {
    tokenCalls++;
    return haveTokenValue;
  }

  @override
  Future<DateTime?> lastBackedUp() async => lastBackup;

  @override
  Future<ResultsBackup> backup({required BackupKey key}) async {
    backupCalls++;
    if (permanentFailures > 0) {
      permanentFailures--;
      throw const RemoteBackupFailure('Token ditolak.', permanent: true);
    }
    if (transientFailures > 0) {
      transientFailures--;
      throw const RemoteBackupFailure('Jaringan terputus.');
    }
    final now = DateTime.now();
    lastBackup = now;
    return ResultsBackup(
      status: StatusBackup.sent,
      amountTransaction: 1,
      time: now,
    );
  }
}

class _TestAutoBackup extends BackupAutomatically {
  _TestAutoBackup(
    super.ref, {
    this.testKey,
    super.changeDebounce,
    super.retryBase,
    super.retryMax,
    super.periodicCheck,
  });

  BackupKey? testKey;

  @override
  Future<BackupKey?> keyWithoutDialog() async => testKey;
}

BackupKey _key() => BackupKey(
  key: List<int>.filled(32, 1),
  salt: List<int>.filled(16, 2),
  pinSalt: List<int>.filled(16, 3),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late _RecordingService service;
  late ConnectionService connection;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.memory();
    // Open the schema before listeners attach so seed inserts are not changes.
    await db.customSelect('SELECT 1').get();
    service = _RecordingService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        storage: _TokenUji(),
      ),
      SettingsRepository(db),
    );
    connection = ConnectionService(
      client: MockClient((_) async => http.Response('', 204)),
    );
    final localDb = db;
    final localService = service;
    final localConnection = connection;
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => localDb),
        backupServiceProvider.overrideWith((ref) async => localService),
        connectionProvider.overrideWith((ref) {
          ref.onDispose(localConnection.dispose);
          return localConnection;
        }),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    db.close();
  });

  _TestAutoBackup make({
    BackupKey? key,
    Duration debounce = const Duration(milliseconds: 15),
    Duration retryBase = const Duration(milliseconds: 20),
    Duration retryMax = const Duration(milliseconds: 80),
  }) {
    final auto = _TestAutoBackup(
      container.read(_refUji),
      testKey: key,
      changeDebounce: debounce,
      retryBase: retryBase,
      retryMax: retryMax,
      periodicCheck: const Duration(hours: 1),
    );
    addTearDown(auto.stop);
    return auto;
  }

  test('start idempotent dan langsung memeriksa backup', () async {
    final auto = make(key: _key());
    await auto.start();
    await auto.start();

    expect(service.tokenCalls, 1);
    expect(service.backupCalls, 1);
  });

  test('perubahan database memicu backup otomatis setelah debounce', () async {
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 1);

    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            name: 'Tunai',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(service.backupCalls, 2);
  });

  test('stop melepas listener perubahan database', () async {
    final auto = make(key: _key());
    await auto.start();
    auto.stop();

    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            name: 'Tunai',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(service.backupCalls, 1);
  });

  test('resume dan flush langsung menjalankan pemeriksaan', () async {
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 1);

    await auto.resume();
    expect(service.backupCalls, 2);

    await auto.flush();
    expect(service.backupCalls, 3);
  });

  test('kegagalan sementara dicoba ulang otomatis', () async {
    service.transientFailures = 1;
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 1);

    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(service.backupCalls, greaterThanOrEqualTo(2));
    expect(service.lastBackup, isNotNull);
  });

  test(
    'tanpa PIN menyimpan alasan blocked lalu bersih setelah PIN aktif',
    () async {
      service.lastBackup = DateTime(2026, 12, 5);
      final auto = make();
      await auto.start();

      expect(service.backupCalls, 0);
      expect(await SettingsRepository(db).backupBlocked(), 'PIN belum aktif');

      auto.testKey = _key();
      await auto.resume();

      expect(service.backupCalls, 1);
      expect(await SettingsRepository(db).backupBlocked(), isNull);
    },
  );

  test('mode lokal tidak butuh token atau koneksi internet', () async {
    service.destinationValue = 'local';
    service.haveTokenValue = false;
    connection.online.value = false;
    final auto = make(key: _key());
    await auto.start();

    expect(service.localBackupCalls, 1);
    expect(service.backupCalls, 0);
    expect(service.tokenCalls, 0);
    expect(await SettingsRepository(db).backupBlocked(), isNull);
  });

  test('mode lokal tanpa folder ditandai blocked bila ada riwayat', () async {
    service.destinationValue = 'local';
    service.localFolderConfigured = false;
    service.lastBackupLocal = DateTime(2026, 12, 5);
    final auto = make(key: _key());
    await auto.start();

    expect(service.localBackupCalls, 0);
    expect(
      await SettingsRepository(db).backupBlocked(),
      contains('folder cadangan lokal'),
    );
  });

  test('mode lokal tanpa PIN tetap blocked', () async {
    service.destinationValue = 'local';
    final auto = make();
    await auto.start();

    expect(service.localBackupCalls, 0);
    expect(await SettingsRepository(db).backupBlocked(), 'PIN belum aktif');
  });

  test('tanpa token dan tanpa riwayat tidak dianggap blocked', () async {
    service.haveTokenValue = false;
    final auto = make(key: _key());
    await auto.start();

    expect(service.backupCalls, 0);
    expect(await SettingsRepository(db).backupBlocked(), isNull);
  });

  test('token hilang setelah punya riwayat ditandai blocked', () async {
    service.haveTokenValue = false;
    service.lastBackup = DateTime(2026, 12, 5);
    final auto = make(key: _key());
    await auto.start();

    expect(await SettingsRepository(db).backupBlocked(), contains('token'));
  });

  test('offline menunda, online kembali langsung mengirim', () async {
    connection.online.value = false;
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 0);
    expect(await SettingsRepository(db).backupBlocked(), isNull);

    connection.online.value = true;
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(service.backupCalls, 1);
  });

  test('notifyDataChanged memicu backup setelah debounce', () async {
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 1);

    auto.notifyDataChanged();
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(service.backupCalls, 2);
  });

  test('preferensi cadangan memicu notify, meta internal tidak', () async {
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 1);

    var changes = 0;
    final repo = SettingsRepository(
      db,
      onBackupRelevantChange: () {
        changes++;
        auto.notifyDataChanged();
      },
    );
    await repo.setTheme('dark');
    await repo.setBackupBlocked('uji');

    expect(changes, 1);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(service.backupCalls, 2);
  });

  test('kegagalan permanen tidak dicoba ulang otomatis', () async {
    service.permanentFailures = 1;
    final auto = make(key: _key());
    await auto.start();
    expect(service.backupCalls, 1);

    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(service.backupCalls, 1);
  });

  test('database pengganti dipantau ulang setelah invalidasi', () async {
    final secondDb = AppDatabase.memory();
    await secondDb.customSelect('SELECT 1').get();
    addTearDown(secondDb.close);
    final secondConnection = ConnectionService(
      client: MockClient((_) async => http.Response('', 204)),
    );
    final secondService = _RecordingService(
      secondDb,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        storage: _TokenUji(),
      ),
      SettingsRepository(secondDb),
    );
    var current = db;
    final localConnection = secondConnection;
    final localService = secondService;
    final second = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => current),
        backupServiceProvider.overrideWith((ref) async => localService),
        connectionProvider.overrideWith((ref) {
          ref.onDispose(localConnection.dispose);
          return localConnection;
        }),
      ],
    );
    addTearDown(second.dispose);
    final auto = _TestAutoBackup(
      second.read(_refUji),
      testKey: _key(),
      changeDebounce: const Duration(milliseconds: 15),
      retryBase: const Duration(milliseconds: 20),
      retryMax: const Duration(milliseconds: 80),
      periodicCheck: const Duration(hours: 1),
    );
    addTearDown(auto.stop);
    await auto.start();
    expect(secondService.backupCalls, 1);

    current = secondDb;
    second.invalidate(appDatabaseProvider);
    await auto.resume();
    expect(secondService.backupCalls, 2);

    await secondDb
        .into(secondDb.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            name: 'Tunai',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(secondService.backupCalls, 3);
  });
}

/// Access real `Ref` from the container without exposing its implementation.
final _refUji = Provider<Ref>((ref) => ref);
