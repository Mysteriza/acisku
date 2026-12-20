import 'dart:convert';

import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/settings/reminder.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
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

/// Replaceable tokens, to test the return of old tokens.
class _TokenChanged implements StorageToken {
  _TokenChanged([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String fresh) async => value = fresh;

  @override
  Future<void> delete() async => value = null;
}

/// Fixed backup key for testing: backups are always sent encrypted,
/// so every call `cadangkan` must carry a key.
/// The device PIN material used lowers the backup key in the test.
///
/// The salt must be the same as `pinSalt` envelope, because recovery is only possible
/// open the envelope with a key derived from the same PIN hash.
final _hashPinUji = List<int>.generate(32, (i) => i + 11);
final _saltPinUji = List<int>.generate(16, (i) => i + 1);
final _testMaterial = (hash: _hashPinUji, salt: _saltPinUji);

Future<BackupKey> keyUji() =>
    BackupKey.fromHashPin(_hashPinUji, pinSalt: _saltPinUji);

/// The payload is wrapped in an encrypted envelope.
///
/// The recovery rejects the load without an envelope, so testing the recovery is mandatory
/// presents the same form as the application sent.
Future<Map<String, dynamic>> innerEnvelope(
  Map<String, Object?> content,
) async => wrapBackup(content, await keyUji());

void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late TransactionRepository transaction;

  setUp(() {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    transaction = TransactionRepository(db);
  });

  tearDown(() => db.close());

  BackupService buildService(http.Client client) => BackupService(
    db,
    BackupRemote(
      urlServer: 'https://cadangan.test',
      client: client,
      storage: _TokenUji(),
    ),
    SettingsRepository(db),
  );

  BackupRemote remote(http.Client client) => BackupRemote(
    urlServer: 'https://cadangan.test',
    client: client,
    storage: _TokenUji(),
  );

  Future<String> newWallet([String name = 'Tunai']) => wallet.save(
    name: name,
    type: WalletType.cash,
    initialBalance: 0,
    icon: 'wallet',
    color: 0xFF1E6B4E,
  );

  Future<String> categoryFirst(String type) async {
    final row = await (db.select(
      db.categories,
    )..where((t) => t.type.equals(type))).get();
    return row.first.id;
  }

  Map<String, Object?> rowTransaction({
    required String id,
    required String walletId,
    required String categoryId,
    int amount = 1000,
  }) => {
    'id': id,
    'type': TransactionType.expense,
    'amount': amount,
    'wallet_id': walletId,
    'category_id': categoryId,
    'note': 'uji',
    'occurred_at': 1700000000000,
    'source': TransactionSource.manual,
    'created_at': 1700000000000,
    'updated_at': 1700000000000,
    'deleted_at': null,
  };

  Map<String, Object?> rowWallet(String id, [String name = 'Dompet']) => {
    'id': id,
    'name': name,
    'type': WalletType.cash,
    'initial_balance': 0,
    'icon': 'wallet',
    'color': 0xFF1E6B4E,
    'sort_order': 0,
    'archived': false,
    'created_at': 1700000000000,
    'updated_at': 1700000000000,
    'deleted_at': null,
  };

  test('muatan memuat versi skema dan daftar transaksi', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      type: TransactionType.expense,
      amount: 25000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    final payload = await buildService(
      MockClient((_) async => http.Response('{}', 200)),
    ).payload();

    expect(payload['schemaVersion'], versionSchemaBackup);
    expect(payload['transactions'], hasLength(1));
    expect(
      (payload['transactions']! as List).first,
      containsPair('amount', 25000),
    );
    expect(payload['wallets'], isNotEmpty);
    expect(payload['categories'], isNotEmpty);
  });

  test(
    'pulihkan mengganti transaksi dan dompet dalam satu transaksi',
    () async {
      final previous = await newWallet('Tunai');
      final category = await categoryFirst(TransactionType.expense);
      await transaction.save(
        type: TransactionType.expense,
        amount: 5000,
        walletId: previous,
        categoryId: category,
        occurredAt: DateTime.now(),
      );

      final amount =
          await buildService(MockClient((_) async => http.Response('{}', 200)))
              .restore({
                'schemaVersion': versionSchemaBackup,
                'wallets': [rowWallet('w-baru', 'Bank')],
                'categories': [
                  {
                    'id': category,
                    'name': 'Lainnya',
                    'type': TransactionType.expense,
                    'icon': 'tag',
                    'color': 0xFF1E6B4E,
                    'sort_order': 0,
                    'default_value': true,
                    'created_at': 1700000000000,
                    'updated_at': 1700000000000,
                    'deleted_at': null,
                  },
                ],
                'transactions': [
                  rowTransaction(
                    id: 'tx-baru',
                    walletId: 'w-baru',
                    categoryId: category,
                    amount: 99000,
                  ),
                ],
                'transfers': <Object?>[],
                'savingGoals': <Object?>[],
                'savingContributions': <Object?>[],
              });

      expect(amount, 1);

      final all = await db.select(db.transactions).get();
      expect(all, hasLength(1));
      expect(all.single.id, 'tx-baru');
      expect(all.single.walletId, 'w-baru');

      final allWallet = await db.select(db.wallets).get();
      expect(allWallet.map((d) => d.id), ['w-baru']);
    },
  );

  test('pulihkan gagal tidak mengubah data lokal', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      type: TransactionType.expense,
      amount: 7000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    final service = buildService(
      MockClient((_) async => http.Response('{}', 200)),
    );

    // The 'w-ghost' wallet was never created, so the transaction insert was breaking
    // foreign key and the entire replacement must be undone.
    await expectLater(
      service.restore({
        'schemaVersion': versionSchemaBackup,
        'wallets': [rowWallet('w-hantu')],
        'transactions': [
          rowTransaction(
            id: 'tx-hantu',
            walletId: 'w-hantu',
            categoryId: category,
          ),
        ],
      }),
      throwsA(anything),
    );

    final all = await db.select(db.transactions).get();
    expect(all, hasLength(1));
    expect(all.single.amount, 7000);
    expect(
      (await db.select(db.wallets).get()).any((d) => d.id == walletId),
      isTrue,
    );
  });

  group('cadangan tanpa amplop ditolak', () {
    // The `format` marker is in the payload, so whoever answers
    // a request to the server can delete it. Its presence or absence does not
    // can be used to decide whether a document is trustworthy.
    test('pulihkanCadangan menolak dokumen tanpa amplop', () async {
      final walletId = await newWallet();
      final category = await categoryFirst(TransactionType.expense);
      await transaction.save(
        type: TransactionType.expense,
        amount: 45000,
        walletId: walletId,
        categoryId: category,
        occurredAt: DateTime.now(),
      );

      final polos = <String, Object?>{
        'schemaVersion': versionSchemaBackup,
        'wallets': [rowWallet('w-palsu', 'Palsu')],
        'transactions': <Object?>[],
        'settings': {MetaKey.autoLockSecond: '180'},
      };

      final service = buildService(
        MockClient((request) async {
          if (request.url.path == '/backups') {
            return http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'palsu', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode(polos), 200);
        }),
      );

      final backup = (await service.backupLatest())!;
      await expectLater(
        service.restoreBackup(backup, material: _testMaterial),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.message,
            'pesan',
            contains('tidak terenkripsi'),
          ),
        ),
      );

      // Local data should not be touched by rejected documents.
      final all = await db.select(db.transactions).get();
      expect(all, hasLength(1));
      expect(all.single.amount, 45000);
      expect(await SettingsRepository(db).autoLockSecond(), 0);
    });

    test('perluPin menolak dokumen tanpa amplop sebelum PIN ditanya', () async {
      final service = buildService(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'schemaVersion': versionSchemaBackup,
              'transactions': <Object?>[],
            }),
            200,
          ),
        ),
      );

      await expectLater(
        service.necessaryPin(
          const BackupInfo(id: 'palsu', time: null, size: 10),
          material: _testMaterial,
        ),
        throwsA(isA<RemoteBackupFailure>()),
      );
    });
  });

  test('muatan tanpa transactions ditolak dan data tetap', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      type: TransactionType.expense,
      amount: 3000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    await expectLater(
      buildService(MockClient((_) async => http.Response('{}', 200)))
          .restore({'schemaVersion': versionSchemaBackup}),
      throwsA(isA<RemoteBackupFailure>()),
    );

    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('pulihkanTerbaru memakai cadangan pertama dari /backups', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);

    // Categories come from the local database so that transaction relationships remain intact.
    final basic = await buildService(
      MockClient((_) async => http.Response('{}', 200)),
    ).payload();
    final content = <String, Object?>{
      ...basic,
      'wallets': [rowWallet(walletId)],
      'transactions': [
        rowTransaction(
          id: 'tx-server',
          walletId: walletId,
          categoryId: category,
        ),
      ],
    };

    final client = MockClient((request) async {
      if (request.url.path == '/backups') {
        return http.Response(
          jsonEncode({
            'backups': [
              {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
              {'id': 'lama', 'time': '2026-10-24T10:00:00Z', 'bytes': 9},
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode(await innerEnvelope(content)), 200);
    });

    final service = buildService(client);
    final latest = await service.backupLatest();
    expect(latest, isNotNull);

    final results = await service.restoreBackup(
      latest!,
      material: _testMaterial,
    );

    expect(results.backup.id, 'baru');
    expect(results.amountTransaction, 1);
    expect((await db.select(db.transactions).get()).single.id, 'tx-server');
  });

  group('sakelar Pengaturan ikut cadangan', () {
    /// The backup load created from the current database.
    Future<Map<String, Object?>> payloadNow() async =>
        buildService(MockClient((_) async => http.Response('{}', 200)))
            .payload();

    test('baca bank dan mode debugging ikut dikirim', () async {
      final repo = SettingsRepository(db);
      await repo.setReadBankActive(true);
      await repo.setDebugActive(true);

      final settings = (await payloadNow())['settings']! as Map<String, String>;

      expect(settings[MetaKey.readBankActive], '1');
      expect(settings[MetaKey.debugActive], '1');
    });

    test('pengingat buatan pengguna ikut kembali setelah pemulihan', () async {
      // Reminders are stored as a list inside a single JSON value; without
      // backup, the user must reorder the clock and messages themselves.
      final repo = SettingsRepository(db);
      await repo.setReminderList(const [
        Reminder(id: 'a', hour: 7, minute: 15, message: 'Sarapan dulu, catat!'),
        Reminder(
          id: 'b',
          hour: 21,
          minute: 0,
          message: 'Rekap belanja hari ini',
        ),
      ]);

      final payload = await payloadNow();
      final settings = payload['settings']! as Map<String, String>;
      expect(settings[MetaKey.reminderList], isNotNull);

      // Restore that load to an empty database.
      await buildService(
        MockClient((request) async {
          if (request.url.path == '/backups') {
            return http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode(await innerEnvelope(payload)), 200);
        }),
      ).restoreBackup(
        (await buildService(
          MockClient(
            (_) async => http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            ),
          ),
        ).backupLatest())!,
        material: _testMaterial,
      );

      final list = await SettingsRepository(db).reminderList();
      expect(list, hasLength(2));
      expect(list.first.hour, 7);
      expect(list.first.message, 'Sarapan dulu, catat!');
      expect(list.last.hour, 21);
    });

    test('pemulihan mengembalikan sakelar dari cadangan', () async {
      final walletId = await newWallet();
      final category = await categoryFirst(TransactionType.expense);

      final content = <String, Object?>{
        ...await payloadNow(),
        'wallets': [rowWallet(walletId)],
        'transactions': [
          rowTransaction(
            id: 'tx-restore',
            walletId: walletId,
            categoryId: category,
          ),
        ],
        'settings': {
          MetaKey.theme: 'dark',
          MetaKey.readBankActive: '1',
          MetaKey.debugActive: '1',
        },
      };

      final service = buildService(
        MockClient((request) async {
          if (request.url.path == '/backups') {
            return http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode(await innerEnvelope(content)), 200);
        }),
      );

      await service.restoreBackup(
        (await service.backupLatest())!,
        material: _testMaterial,
      );

      final repo = SettingsRepository(db);
      expect(await repo.readBankActive(), isTrue);
      expect(await repo.debugActive(), isTrue);
      expect(await repo.theme(), 'dark');
    });

    test(
      'cadangan lama tanpa sakelar tidak mematikan setelan perangkat',
      () async {
        // Backups from versions before both switches were backed up: section
        // `settings` doesn't contain the key, so the value on the device persists.
        final repo = SettingsRepository(db);
        await repo.setReadBankActive(true);
        await repo.setDebugActive(true);

        final walletId = await newWallet();
        final category = await categoryFirst(TransactionType.expense);
        final content = <String, Object?>{
          ...await payloadNow(),
          'wallets': [rowWallet(walletId)],
          'transactions': [
            rowTransaction(
              id: 'tx-lama',
              walletId: walletId,
              categoryId: category,
            ),
          ],
          'settings': {MetaKey.theme: 'light'},
        };

        final service = buildService(
          MockClient((request) async {
            if (request.url.path == '/backups') {
              return http.Response(
                jsonEncode({
                  'backups': [
                    {'id': 'lama', 'time': '2026-10-24T10:00:00Z', 'bytes': 9},
                  ],
                }),
                200,
              );
            }
            return http.Response(jsonEncode(await innerEnvelope(content)), 200);
          }),
        );

        await service.restoreBackup(
          (await service.backupLatest())!,
          material: _testMaterial,
        );

        expect(await repo.theme(), 'light');
        expect(await repo.readBankActive(), isTrue);
        expect(await repo.debugActive(), isTrue);
      },
    );
  });

  test('cadanganTerbaru kosong saat server belum punya backup', () async {
    final empty = await buildService(
      MockClient((_) async => http.Response('{"backups":[]}', 200)),
    ).backupLatest();

    expect(empty, isNull);
  });

  test('isi cadangan bertipe salah ditolak dengan pesan yang jelas', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      type: TransactionType.expense,
      amount: 4500,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    // `id` is not a String. In the past, this was only discovered from a cast failure in the middle
    // replacement of contents; Now check first so that the message
    // mentions the cause and local data is not touched at all.
    await expectLater(
      buildService(MockClient((_) async => http.Response('{}', 200))).restore({
        'schemaVersion': versionSchemaBackup,
        'transactions': [
          {
            'id': 123,
            'type': TransactionType.expense,
            'amount': 1000,
            'wallet_id': walletId,
            'category_id': category,
            'occurred_at': 1700000000000,
            'created_at': 1700000000000,
            'updated_at': 1700000000000,
          },
        ],
      }),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.message,
          'pesan',
          allOf(contains('tidak sah'), contains('id')),
        ),
      ),
    );

    expect((await db.select(db.transactions).get()).single.amount, 4500);
  });

  test('cadangan dari versi lebih baru ditolak', () async {
    await expectLater(
      buildService(
        MockClient((_) async => http.Response('{}', 200)),
      ).restore({'schemaVersion': versionSchemaBackup + 1, 'transactions': []}),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.message,
          'pesan',
          contains('versi lebih baru'),
        ),
      ),
    );
  });

  test('database kosong tidak mengirim cadangan kosong', () async {
    var delivery = 0;
    final service = buildService(
      MockClient((_) async {
        delivery += 1;
        return http.Response('{"ok":true}', 200);
      }),
    );

    final results = await service.backup(key: await keyUji());

    expect(results.status, StatusBackup.notChanged);
    expect(results.amountTransaction, 0);
    expect(results.time, isNull);
    expect(delivery, 0, reason: 'belum ada data, jangan buat cadangan kosong');
  });

  test('kiriman kedua dilewati bila isi tidak berubah', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      type: TransactionType.expense,
      amount: 12000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    var delivery = 0;
    final client = MockClient((_) async {
      delivery += 1;
      return http.Response('{"ok":true,"id":"b-1"}', 200);
    });
    final service = buildService(client);

    final first = await service.backup(key: await keyUji());
    expect(first.status, StatusBackup.sent);
    expect(first.amountTransaction, 1);
    expect(delivery, 1);
    expect(await service.lastBackedUp(), isNotNull);

    final second = await service.backup(key: await keyUji());
    expect(second.status, StatusBackup.notChanged);
    expect(delivery, 1, reason: 'isi sama, tidak boleh dikirim ulang');

    await transaction.save(
      type: TransactionType.expense,
      amount: 30000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    final third = await service.backup(key: await keyUji());
    expect(third.status, StatusBackup.sent);
    expect(third.amountTransaction, 2);
    expect(delivery, 2);
  });

  test('penghapusan transaksi juga terdeteksi sebagai perubahan', () async {
    final walletId = await newWallet();
    final category = await categoryFirst(TransactionType.expense);
    final id = await transaction.save(
      type: TransactionType.expense,
      amount: 8000,
      walletId: walletId,
      categoryId: category,
      occurredAt: DateTime.now(),
    );

    var delivery = 0;
    final service = buildService(
      MockClient((_) async {
        delivery += 1;
        return http.Response('{"ok":true}', 200);
      }),
    );

    expect(
      (await service.backup(key: await keyUji())).status,
      StatusBackup.sent,
    );
    await transaction.delete(id);
    expect(
      (await service.backup(key: await keyUji())).status,
      StatusBackup.sent,
    );
    expect(delivery, 2);
  });

  test('token ditolak dikembalikan ke token lama', () async {
    final storage = _TokenChanged('token-lama');
    final service = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('no', 401)),
        storage: storage,
      ),
      SettingsRepository(db),
    );

    await expectLater(
      service.saveTokenVerified('token-baru'),
      throwsA(isA<RemoteBackupFailure>()),
    );
    expect(storage.value, 'token-lama');
  });

  test('token yang diterima server tersimpan', () async {
    final storage = _TokenChanged();
    final service = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        storage: storage,
      ),
      SettingsRepository(db),
    );

    await service.saveTokenVerified('  token-baru  ');

    expect(storage.value, 'token-baru');
  });

  test('remote.punyaToken membaca penyimpanan aman', () async {
    final client = MockClient((_) async => http.Response('{}', 200));
    expect(await remote(client).haveToken(), isTrue);
  });

  test(
    'preferensi ikut dicadangkan tanpa rahasia dan pembukuan lokal',
    () async {
      final settingsRepo = SettingsRepository(db);
      await settingsRepo.setTheme('dark');
      await settingsRepo.setAutoLockSecond(60);
      await settingsRepo.setOnboardingDone(true);
      await settingsRepo.setPermissionRequested(true);
      await settingsRepo.setFingerprintBackup('sidik-lama');

      final payload = await buildService(
        MockClient((_) async => http.Response('{}', 200)),
      ).payload();

      final settings = payload['settings']! as Map<String, String>;
      expect(settings['theme'], 'dark');
      expect(settings['auto_lock_seconds'], '60');

      // Device accounting should not be involved: the new device restores it
      // will skip onboarding even though the PIN has never been created.
      expect(settings.containsKey(MetaKey.onboardingDone), isFalse);
      expect(settings.containsKey(MetaKey.permissionRequested), isFalse);
      expect(settings.containsKey(MetaKey.fingerprintBackup), isFalse);

      // No secret value is leaked to the payload.
      final text = jsonEncode(payload);
      expect(text, isNot(contains('token-uji')));
      expect(text.toLowerCase(), isNot(contains('api')));
    },
  );

  test('pemulihan menerapkan preferensi dari cadangan', () async {
    final settings = SettingsRepository(db);
    await settings.setTheme('light');

    await buildService(MockClient((_) async => http.Response('{}', 200)))
        .restore({
          'schemaVersion': versionSchemaBackup,
          'transactions': <Object?>[],
          'settings': {'theme': 'dark', 'auto_lock_seconds': '120'},
        });

    expect(await settings.theme(), 'dark');
    expect(await settings.autoLockSecond(), 120);
  });

  test('cadangan tanpa settings mempertahankan preferensi lokal', () async {
    final settings = SettingsRepository(db);
    await settings.setTheme('light');

    await buildService(MockClient((_) async => http.Response('{}', 200)))
        .restore({
          'schemaVersion': versionSchemaBackup,
          'transactions': <Object?>[],
        });

    // There is no settings section: local preferences are left as is.
    expect(await settings.theme(), 'light');
  });

  test(
    'cadangan versi lama ditolak dan diminta membuat cadangan baru',
    () async {
      await expectLater(
        buildService(MockClient((_) async => http.Response('{}', 200)))
            .restore({'schemaVersion': 1, 'transactions': <Object?>[]}),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.message,
            'pesan',
            allOf(contains('versi lama'), contains('cadangan baru')),
          ),
        ),
      );
    },
  );

  group('kegagalan permanen', () {
    /// A server that rejects every request with a certain code.
    MockClient refuse(int status) =>
        MockClient((_) async => http.Response('{}', status));

    /// One transaction so that the contents of the database are considered worthy of being backed up.
    /// Without this `cadangkan` skips sending (database is empty).
    Future<void> availableTransaction() async {
      final walletId = await newWallet();
      await transaction.save(
        type: TransactionType.expense,
        amount: 1000,
        walletId: walletId,
        categoryId: await categoryFirst(TransactionType.expense),
        occurredAt: DateTime(2026, 3, 10),
      );
    }

    test('token ditolak dicatat supaya terlihat di Pengaturan', () async {
      final settings = SettingsRepository(db);
      await availableTransaction();

      await expectLater(
        buildService(refuse(401)).backup(key: await keyUji()),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.permanent,
            'permanen',
            true,
          ),
        ),
      );

      final failed = await settings.backupFailed();
      expect(failed, isNotNull);
      expect(failed!.message, contains('Token'));
    });

    test('jaringan sesaat tidak dicatat', () async {
      final settings = SettingsRepository(db);
      await availableTransaction();

      await expectLater(
        buildService(refuse(500)).backup(key: await keyUji()),
        throwsA(isA<RemoteBackupFailure>()),
      );

      expect(
        await settings.backupFailed(),
        isNull,
        reason: 'server bermasalah sesaat bukan urusan pengguna',
      );
    });

    test('cadangan yang berhasil menghapus note lama', () async {
      final settings = SettingsRepository(db);
      await availableTransaction();
      await settings.setBackupFailed(
        'Token cadangan salah atau tidak berlaku.',
      );

      await buildService(MockClient((_) async => http.Response('{}', 200)))
          .backup(key: await keyUji());

      expect(await settings.backupFailed(), isNull);
    });
  });

  group('pratinjau pemulihan', () {
    test('menghitung isi tanpa menyentuh data lokal', () async {
      await newWallet('Tunai');
      await newWallet('Jago');
      await transaction.save(
        type: TransactionType.expense,
        amount: 25000,
        walletId: (await db.select(db.wallets).get()).first.id,
        categoryId: await categoryFirst(TransactionType.expense),
        occurredAt: DateTime(2026, 3, 10),
      );
      final before = (await db.select(db.transactions).get()).length;

      final content = {
        'schemaVersion': versionSchemaBackup,
        'transactions': <Object?>[
          {'id': 'x1'},
          {'id': 'x2'},
        ],
        'wallets': <Object?>[
          {'id': 'w1'},
        ],
        'categories': <Object?>[
          {'id': 'k1'},
        ],
        'savingGoals': <Object?>[],
      };
      final envelope = await innerEnvelope(content);

      final serviceUji = buildService(
        MockClient((_) async => http.Response(jsonEncode(envelope), 200)),
      );
      final preview = await serviceUji.openPreview(
        const BackupInfo(id: 'c1'),
        pin: '123456',
        material: _testMaterial,
      );

      expect(preview.amountTransaction, 2);
      expect(preview.amountWallet, 1);
      expect(preview.amountCategory, 1);
      expect(preview.amountTarget, 0);
      expect(
        (await db.select(db.transactions).get()).length,
        before,
        reason: 'pratinjau tidak boleh menulis apa pun',
      );
    });

    test('menerapkan pratinjau mengganti isi database', () async {
      await newWallet('Tunai');
      final content = {
        'schemaVersion': versionSchemaBackup,
        'transactions': <Object?>[],
        'wallets': <Object?>[],
        'categories': <Object?>[],
        'savingGoals': <Object?>[],
        'savingContributions': <Object?>[],
        'transfers': <Object?>[],
      };
      final envelope = await innerEnvelope(content);
      final serviceUji = buildService(
        MockClient((_) async => http.Response(jsonEncode(envelope), 200)),
      );

      final preview = await serviceUji.openPreview(
        const BackupInfo(id: 'c1'),
        pin: '123456',
        material: _testMaterial,
      );
      await serviceUji.applyPreview(preview);

      expect(await db.select(db.wallets).get(), isEmpty);
    });
    test('muatan lokal bisa dipakai untuk membatalkan pemulihan', () async {
      await newWallet('Tunai');
      final serviceUji = buildService(
        MockClient((_) async => http.Response('{}', 200)),
      );
      final before = await serviceUji.payload();

      // Recovery empties wallet...
      await serviceUji.restore({
        'schemaVersion': versionSchemaBackup,
        'transactions': <Object?>[],
        'wallets': <Object?>[],
        'categories': <Object?>[],
        'savingGoals': <Object?>[],
        'savingContributions': <Object?>[],
        'transfers': <Object?>[],
      });
      expect(await db.select(db.wallets).get(), isEmpty);

      // ...then a copy in memory restores it.
      await serviceUji.restore(before);
      expect(await db.select(db.wallets).get(), hasLength(1));
    });
  });

  group('validasi isi cadangan', () {
    MockClient normal() => MockClient((_) async => http.Response('{}', 200));

    /// Minimum complete load: one wallet, two categories, valid transactions.
    Map<String, Object?> payload({
      Map<String, Object?>? transaction,
      Map<String, Object?>? transfer,
      Map<String, Object?>? target,
      List<Object?>? wallet,
    }) => {
      'schemaVersion': versionSchemaBackup,
      'wallets':
          wallet ??
          [
            {
              'id': 'w1',
              'name': 'Tunai',
              'type': WalletType.cash,
              'initial_balance': 0,
              'icon': 'wallet',
              'color': 1,
              'sort_order': 0,
              'archived': false,
              'created_at': 1,
              'updated_at': 1,
              'deleted_at': null,
            },
          ],
      'categories': [
        {
          'id': 'k1',
          'name': 'Makan',
          'type': TransactionType.expense,
          'icon': 'label',
          'color': 1,
          'sort_order': 0,
          'default_value': false,
          'created_at': 1,
          'updated_at': 1,
          'deleted_at': null,
        },
      ],
      'transactions': [
        transaction ??
            {
              'id': 't1',
              'type': TransactionType.expense,
              'amount': 1000,
              'wallet_id': 'w1',
              'category_id': 'k1',
              'note': null,
              'occurred_at': 1,
              'source': TransactionSource.manual,
              'created_at': 1,
              'updated_at': 1,
              'deleted_at': null,
            },
      ],
      'transfers': [?transfer],
      'savingGoals': [?target],
      'savingContributions': <Object?>[],
      'settings': <String, String>{},
    };

    Future<void> refuse(Map<String, Object?> content, String cause) async {
      // Local data is prepared first, then ensured that it has not changed.
      await newWallet('Tunai');
      final before = (await db.select(db.wallets).get()).length;

      await expectLater(
        buildService(normal()).restore(content as Map<String, dynamic>),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.message,
            'pesan',
            allOf(contains('tidak sah'), contains(cause)),
          ),
        ),
      );

      expect(
        (await db.select(db.wallets).get()).length,
        before,
        reason: 'penolakan tidak boleh menyentuh data lokal',
      );
    }

    test('nominal nol ditolak', () async {
      await refuse(
        payload(
          transaction: {
            'id': 't1',
            'type': TransactionType.expense,
            'amount': 0,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'occurred_at': 1,
            'created_at': 1,
            'updated_at': 1,
          },
        ),
        'nominal',
      );
    });

    test('nominal negatif ditolak', () async {
      await refuse(
        payload(
          transaction: {
            'id': 't1',
            'type': TransactionType.expense,
            'amount': -500,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'occurred_at': 1,
            'created_at': 1,
            'updated_at': 1,
          },
        ),
        'nominal',
      );
    });

    test('jenis transaksi asing ditolak', () async {
      await refuse(
        payload(
          transaction: {
            'id': 't1',
            'type': 'transfer',
            'amount': 1000,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'occurred_at': 1,
            'created_at': 1,
            'updated_at': 1,
          },
        ),
        'jenis',
      );
    });

    test('transaksi menunjuk dompet yang tidak ada ditolak', () async {
      await refuse(
        payload(
          transaction: {
            'id': 't1',
            'type': TransactionType.expense,
            'amount': 1000,
            'wallet_id': 'tidak-ada',
            'category_id': 'k1',
            'occurred_at': 1,
            'created_at': 1,
            'updated_at': 1,
          },
        ),
        'dompet',
      );
    });

    test('jenis kategori yang tidak cocok ditolak', () async {
      // Income categories are used for expenditure transactions: reports
      // category will enter the amount into the wrong column.
      final content = payload(
        transaction: {
          'id': 't1',
          'type': TransactionType.income,
          'amount': 1000,
          'wallet_id': 'w1',
          'category_id': 'k1',
          'occurred_at': 1,
          'created_at': 1,
          'updated_at': 1,
        },
      );
      await refuse(content, 'kategori');
    });

    test('transfer ke dompet yang sama ditolak', () async {
      await refuse(
        payload(
          transfer: {
            'id': 'tr1',
            'from_wallet_id': 'w1',
            'to_wallet_id': 'w1',
            'amount': 1000,
            'note': null,
            'occurred_at': 1,
            'created_at': 1,
            'updated_at': 1,
            'deleted_at': null,
          },
        ),
        'dompet yang sama',
      );
    });

    test('target tabungan bernilai nol ditolak', () async {
      await refuse(
        payload(
          target: {
            'id': 'g1',
            'name': 'Liburan',
            'target_amount': 0,
            'deadline': null,
            'icon': 'savings',
            'color': 1,
            'achieved_at': null,
            'created_at': 1,
            'updated_at': 1,
            'deleted_at': null,
          },
        ),
        'target',
      );
    });

    test('muatan yang sah tetap bisa dipulihkan', () async {
      await buildService(normal()).restore(payload() as Map<String, dynamic>);

      expect(await db.select(db.wallets).get(), hasLength(1));
      expect(await db.select(db.transactions).get(), hasLength(1));
    });

    test('transaksi bersumber tabungan ikut tersimpan dan pulih', () async {
      // The source of savings funds must survive beyond reserves: if `goal_id`
      // lost, the expenditure turns out to be sourceless and rejected when
      // recovered (or worse, cut the wrong wallet).
      final goalId = await GoalRepository(
        db,
      ).save(name: 'Liburan', targetAmount: 500000, icon: 'savings', color: 1);
      // Funds must be there first: spending from savings is not allowed
      // exceeds the funds collected.
      await GoalRepository(db).addFund(goalId: goalId, amount: 100000);
      await TransactionRepository(db).save(
        type: TransactionType.expense,
        amount: 25000,
        goalId: goalId,
        categoryId: await categoryFirst(TransactionType.expense),
        occurredAt: DateTime(2026, 3, 10),
      );

      final service = buildService(normal());
      final content = await service.payload();
      final row = (content['transactions']! as List).single as Map;
      expect(row['goal_id'], goalId);
      expect(row['wallet_id'], isNull);

      // Restore to a cleared database: the savings source remains.
      await db.deleteEntireData();
      await service.restore(content);

      final recovered = (await db.select(db.transactions).get()).single;
      expect(recovered.goalId, goalId);
      expect(recovered.walletId, isNull);
    });

    test('cadangan dengan dua sumber dana ditolak', () async {
      final content = payload(
        transaction: {
          'id': 't1',
          'type': TransactionType.expense,
          'amount': 1000,
          'wallet_id': 'w1',
          'goal_id': 'g1',
          'category_id': 'k1',
          'occurred_at': 1,
          'created_at': 1,
          'updated_at': 1,
        },
      );
      await refuse(content, 'sumber dana');
    });
  });
}
