import 'dart:convert';

import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/backup/local_backup_storage.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenUji implements StorageToken {
  @override
  Future<String?> read() async => '';

  @override
  Future<void> write(String value) async {}

  @override
  Future<void> delete() async {}
}

class _FakeLocalStorage implements LocalBackupStorage {
  String? pickedUri = 'content://acisku/tree/Documents%2FAcisku';
  String folderLabel = 'Acisku';
  final Map<String, String> files = {};
  final Map<String, DateTime> modified = {};

  @override
  Future<String?> pickFolder() async => pickedUri;

  @override
  Future<String?> folderName(String uri) async => folderLabel;

  @override
  Future<String> write({
    required String folderUri,
    required String fileName,
    required String content,
  }) async {
    files[fileName] = content;
    modified[fileName] = DateTime(2026, 12, 29, 10, files.length);
    return 'content://acisku/document/$fileName';
  }

  @override
  Future<List<LocalBackupFile>> list(String folderUri) async => [
    for (final entry in files.entries)
      LocalBackupFile(
        id: 'content://acisku/document/${entry.key}',
        name: entry.key,
        modified: modified[entry.key]!,
        size: entry.value.length,
      ),
  ];

  @override
  Future<String> read(String fileUri) async {
    final name = fileUri.split('/').last;
    final content = files[name];
    if (content == null) {
      throw const LocalBackupFailure('Berkas tidak ditemukan.');
    }
    return content;
  }

  @override
  Future<void> delete(String fileUri) async {
    files.remove(fileUri.split('/').last);
  }
}

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late _FakeLocalStorage local;
  late BackupService service;
  final hash = List<int>.filled(32, 1);
  final salt = List<int>.filled(16, 2);
  final pinSalt = List<int>.filled(16, 3);

  setUp(() {
    db = AppDatabase.memory();
    settings = SettingsRepository(db);
    local = _FakeLocalStorage();
    service = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        storage: _TokenUji(),
      ),
      settings,
      localStorage: local,
    );
  });

  tearDown(() => db.close());

  Future<BackupKey> key() =>
      BackupKey.fromHashPin(hash, salt: salt, pinSalt: pinSalt);

  test('backup lokal menulis amplop terenkripsi dan idempoten', () async {
    await WalletRepository(db).save(
      name: 'Tunai',
      type: 'cash',
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await settings.setLocalBackupFolder(
      'content://acisku/tree/Documents%2FAcisku',
    );

    final first = await service.backupLocal(key: await key());
    expect(first.status, StatusBackup.sent);
    expect(local.files, hasLength(1));
    final raw = jsonDecode(local.files.values.single) as Map<String, dynamic>;
    expect(raw['format'], formatBackupEncrypted);
    expect(local.files.values.single, isNot(contains('Tunai')));

    final second = await service.backupLocal(key: await key());
    expect(second.status, StatusBackup.notChanged);
    expect(local.files, hasLength(1));
    expect(await service.lastBackedUpLocal(), isNotNull);
    expect(await service.localFolderName(), 'Acisku');
  });

  test('backup lokal butuh folder yang dipilih', () async {
    await WalletRepository(db).save(
      name: 'Tunai',
      type: 'cash',
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await expectLater(
      service.backupLocal(key: await key()),
      throwsA(
        isA<LocalBackupFailure>().having((e) => e.permanent, 'permanen', true),
      ),
    );
  });

  test('pemilihan folder tersimpan dan nama folder terbaca', () async {
    final name = await service.pickLocalFolder();
    expect(name, 'Acisku');
    expect(
      await service.localFolder(),
      'content://acisku/tree/Documents%2FAcisku',
    );
  });

  test('hanya lima cadangan lokal terbaru yang dipertahankan', () async {
    await settings.setLocalBackupFolder(
      'content://acisku/tree/Documents%2FAcisku',
    );
    for (var i = 0; i < 7; i++) {
      await WalletRepository(db).save(
        name: 'Dompet $i',
        type: 'cash',
        initialBalance: 1000 + i,
        icon: 'wallet',
        color: 0xFF1E6B4E,
      );
      final results = await service.backupLocal(key: await key());
      expect(results.status, StatusBackup.sent);
    }
    expect(local.files, hasLength(BackupService.localBackupRetention));
    final latest = await service.backupLatestLocal();
    expect(latest, isNotNull);
    expect(await service.localBackups(), hasLength(5));
  });

  test('pulihkan dari backup lokal mengembalikan data', () async {
    final wallet = WalletRepository(db);
    await wallet.save(
      name: 'Tunai',
      type: 'cash',
      initialBalance: 100000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    await settings.setLocalBackupFolder(
      'content://acisku/tree/Documents%2FAcisku',
    );
    await service.backupLocal(key: await key());

    await wallet.save(
      name: 'Dompet Tambahan',
      type: 'bank',
      initialBalance: 50000,
      icon: 'bank',
      color: 0xFF1E6B4E,
    );
    expect(await db.select(db.wallets).get(), hasLength(2));

    final latest = await service.backupLatestLocal();
    expect(latest, isNotNull);
    expect(await service.necessaryPinLocal(latest!), isTrue);
    final preview = await service.openPreviewLocal(
      latest,
      material: (hash: hash, salt: pinSalt),
    );
    expect(preview.amountWallet, 1);
    final restored = await service.applyPreview(preview, fromCloud: false);
    expect(restored.amountTransaction, 0);
    expect(await db.select(db.wallets).get(), hasLength(1));
    expect(await settings.fingerprintBackupLocal(), isNotNull);
    expect(await settings.fingerprintBackup(), isEmpty);
  });
}
