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
  Future<void> write(String nilai) async {}

  @override
  Future<void> delete() async {}
}

/// Replaceable tokens, to test the return of old tokens.
class _TokenChanged implements StorageToken {
  _TokenChanged([this.nilai]);

  String? nilai;

  @override
  Future<String?> read() async => nilai;

  @override
  Future<void> write(String baru) async => nilai = baru;

  @override
  Future<void> delete() async => nilai = null;
}

/// Fixed backup key for testing: backups are always sent encrypted,
/// so every call `cadangkan` must carry a key.
/// The device PIN material used lowers the backup key in the test.
///
/// The salt must be the same as `pinSalt` envelope, because recovery is only possible
/// open the envelope with a key derived from the same PIN hash.
final _hashPinUji = List<int>.generate(32, (i) => i + 11);
final _saltPinUji = List<int>.generate(16, (i) => i + 1);
final _bahanUji = (hash: _hashPinUji, salt: _saltPinUji);

Future<BackupKey> keyUji() =>
    BackupKey.fromHashPin(_hashPinUji, pinSalt: _saltPinUji);

/// The payload is wrapped in an encrypted envelope.
///
/// The recovery rejects the load without an envelope, so testing the recovery is mandatory
/// presents the same form as the application sent.
Future<Map<String, dynamic>> innerEnvelope(Map<String, Object?> isi) async =>
    wrapBackup(isi, await keyUji());

/// Native SQLite database (memory mode) plus mock server client.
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

  Future<String> walletBaru([String nama = 'Tunai']) => wallet.save(
    nama: nama,
    tipe: WalletType.cash,
    saldoAwal: 0,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> categoryFirst(String tipe) async {
    final row = await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(tipe))).get();
    return row.first.id;
  }

  Map<String, Object?> rowTransaction({
    required String id,
    required String walletId,
    required String categoryId,
    int nominal = 1000,
  }) => {
    'id': id,
    'tipe': TransactionType.expense,
    'nominal': nominal,
    'wallet_id': walletId,
    'category_id': categoryId,
    'catatan': 'uji',
    'terjadi_pada': 1700000000000,
    'sumber': TransactionSource.manual,
    'dibuat_pada': 1700000000000,
    'diubah_pada': 1700000000000,
    'dihapus_pada': null,
  };

  Map<String, Object?> rowWallet(String id, [String nama = 'Dompet']) => {
    'id': id,
    'nama': nama,
    'tipe': WalletType.cash,
    'saldo_awal': 0,
    'ikon': 'wallet',
    'warna': 0xFF1E6B4E,
    'urutan': 0,
    'diarsipkan': false,
    'dibuat_pada': 1700000000000,
    'diubah_pada': 1700000000000,
    'dihapus_pada': null,
  };

  test('muatan memuat versi skema dan daftar transaksi', () async {
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 25000,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    final payload = await buildService(
      MockClient((_) async => http.Response('{}', 200)),
    ).payload();

    expect(payload['schemaVersion'], versionSchemaBackup);
    expect(payload['transactions'], hasLength(1));
    expect(
      (payload['transactions']! as List).first,
      containsPair('nominal', 25000),
    );
    expect(payload['wallets'], isNotEmpty);
    expect(payload['categories'], isNotEmpty);
  });

  test(
    'pulihkan mengganti transaksi dan dompet dalam satu transaksi',
    () async {
      final lama = await walletBaru('Tunai');
      final category = await categoryFirst(TransactionType.expense);
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 5000,
        walletId: lama,
        categoryId: category,
        terjadiPada: DateTime.now(),
      );

      final amount =
          await buildService(MockClient((_) async => http.Response('{}', 200)))
              .restore({
                'schemaVersion': 1,
                'wallets': [rowWallet('w-baru', 'Bank')],
                'categories': [
                  {
                    'id': category,
                    'nama': 'Lainnya',
                    'tipe': TransactionType.expense,
                    'ikon': 'tag',
                    'warna': 0xFF1E6B4E,
                    'urutan': 0,
                    'bawaan': true,
                    'dibuat_pada': 1700000000000,
                    'diubah_pada': 1700000000000,
                    'dihapus_pada': null,
                  },
                ],
                'transactions': [
                  rowTransaction(
                    id: 'tx-baru',
                    walletId: 'w-baru',
                    categoryId: category,
                    nominal: 99000,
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
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 7000,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    final service = buildService(
      MockClient((_) async => http.Response('{}', 200)),
    );

    // The 'w-ghost' wallet was never created, so the transaction insert was breaking
    // foreign key and the entire replacement must be undone.
    await expectLater(
      service.restore({
        'schemaVersion': 1,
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
    expect(all.single.nominal, 7000);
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
      final walletId = await walletBaru();
      final category = await categoryFirst(TransactionType.expense);
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 45000,
        walletId: walletId,
        categoryId: category,
        terjadiPada: DateTime.now(),
      );

      final polos = <String, Object?>{
        'schemaVersion': 2,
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
        service.restoreBackup(backup, bahan: _bahanUji),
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
      expect(all.single.nominal, 45000);
      expect(await SettingsRepository(db).autoLockSecond(), 0);
    });

    test('perluPin menolak dokumen tanpa amplop sebelum PIN ditanya', () async {
      final service = buildService(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'schemaVersion': 2, 'transactions': <Object?>[]}),
            200,
          ),
        ),
      );

      await expectLater(
        service.necessaryPin(
          const BackupInfo(id: 'palsu', time: null, size: 10),
          bahan: _bahanUji,
        ),
        throwsA(isA<RemoteBackupFailure>()),
      );
    });
  });

  test('muatan tanpa transactions ditolak dan data tetap', () async {
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 3000,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    await expectLater(
      buildService(MockClient((_) async => http.Response('{}', 200)))
          .restore({'schemaVersion': 1}),
      throwsA(isA<RemoteBackupFailure>()),
    );

    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('pulihkanTerbaru memakai cadangan pertama dari /backups', () async {
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);

    // Categories come from the local database so that transaction relationships remain intact.
    final basic = await buildService(
      MockClient((_) async => http.Response('{}', 200)),
    ).payload();
    final isi = <String, Object?>{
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
      return http.Response(jsonEncode(await innerEnvelope(isi)), 200);
    });

    final service = buildService(client);
    final latest = await service.backupLatest();
    expect(latest, isNotNull);

    final results = await service.restoreBackup(latest!, bahan: _bahanUji);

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
        bahan: _bahanUji,
      );

      final list = await SettingsRepository(db).reminderList();
      expect(list, hasLength(2));
      expect(list.first.hour, 7);
      expect(list.first.message, 'Sarapan dulu, catat!');
      expect(list.last.hour, 21);
    });

    test('pemulihan mengembalikan sakelar dari cadangan', () async {
      final walletId = await walletBaru();
      final category = await categoryFirst(TransactionType.expense);

      final isi = <String, Object?>{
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
          MetaKey.tema: 'gelap',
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
          return http.Response(jsonEncode(await innerEnvelope(isi)), 200);
        }),
      );

      await service.restoreBackup(
        (await service.backupLatest())!,
        bahan: _bahanUji,
      );

      final repo = SettingsRepository(db);
      expect(await repo.readBankActive(), isTrue);
      expect(await repo.debugActive(), isTrue);
      expect(await repo.tema(), 'gelap');
    });

    test(
      'cadangan lama tanpa sakelar tidak mematikan setelan perangkat',
      () async {
        // Backups from versions before both switches were backed up: section
        // `settings` doesn't contain the key, so the value on the device persists.
        final repo = SettingsRepository(db);
        await repo.setReadBankActive(true);
        await repo.setDebugActive(true);

        final walletId = await walletBaru();
        final category = await categoryFirst(TransactionType.expense);
        final isi = <String, Object?>{
          ...await payloadNow(),
          'wallets': [rowWallet(walletId)],
          'transactions': [
            rowTransaction(
              id: 'tx-lama',
              walletId: walletId,
              categoryId: category,
            ),
          ],
          'settings': {MetaKey.tema: 'terang'},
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
            return http.Response(jsonEncode(await innerEnvelope(isi)), 200);
          }),
        );

        await service.restoreBackup(
          (await service.backupLatest())!,
          bahan: _bahanUji,
        );

        expect(await repo.tema(), 'terang');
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
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 4500,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    // `id` is not a String. In the past, this was only discovered from a cast failure in the middle
    // replacement of contents; Now check first so that the message
    // mentions the cause and local data is not touched at all.
    await expectLater(
      buildService(MockClient((_) async => http.Response('{}', 200))).restore({
        'schemaVersion': 1,
        'transactions': [
          {
            'id': 123,
            'tipe': TransactionType.expense,
            'nominal': 1000,
            'wallet_id': walletId,
            'category_id': category,
            'terjadi_pada': 1700000000000,
            'dibuat_pada': 1700000000000,
            'diubah_pada': 1700000000000,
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

    expect((await db.select(db.transactions).get()).single.nominal, 4500);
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

    final results = await service.backup(kunci: await keyUji());

    expect(results.status, StatusBackup.notChanged);
    expect(results.amountTransaction, 0);
    expect(results.time, isNull);
    expect(delivery, 0, reason: 'belum ada data, jangan buat cadangan kosong');
  });

  test('kiriman kedua dilewati bila isi tidak berubah', () async {
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);
    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 12000,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    var delivery = 0;
    final client = MockClient((_) async {
      delivery += 1;
      return http.Response('{"ok":true,"id":"b-1"}', 200);
    });
    final service = buildService(client);

    final first = await service.backup(kunci: await keyUji());
    expect(first.status, StatusBackup.sent);
    expect(first.amountTransaction, 1);
    expect(delivery, 1);
    expect(await service.lastBackedUp(), isNotNull);

    final second = await service.backup(kunci: await keyUji());
    expect(second.status, StatusBackup.notChanged);
    expect(delivery, 1, reason: 'isi sama, tidak boleh dikirim ulang');

    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 30000,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    final third = await service.backup(kunci: await keyUji());
    expect(third.status, StatusBackup.sent);
    expect(third.amountTransaction, 2);
    expect(delivery, 2);
  });

  test('penghapusan transaksi juga terdeteksi sebagai perubahan', () async {
    final walletId = await walletBaru();
    final category = await categoryFirst(TransactionType.expense);
    final id = await transaction.save(
      tipe: TransactionType.expense,
      nominal: 8000,
      walletId: walletId,
      categoryId: category,
      terjadiPada: DateTime.now(),
    );

    var delivery = 0;
    final service = buildService(
      MockClient((_) async {
        delivery += 1;
        return http.Response('{"ok":true}', 200);
      }),
    );

    expect(
      (await service.backup(kunci: await keyUji())).status,
      StatusBackup.sent,
    );
    await transaction.delete(id);
    expect(
      (await service.backup(kunci: await keyUji())).status,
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
    expect(storage.nilai, 'token-lama');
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

    expect(storage.nilai, 'token-baru');
  });

  test('remote.punyaToken membaca penyimpanan aman', () async {
    final client = MockClient((_) async => http.Response('{}', 200));
    expect(await remote(client).haveToken(), isTrue);
  });

  test(
    'preferensi ikut dicadangkan tanpa rahasia dan pembukuan lokal',
    () async {
      final settingsRepo = SettingsRepository(db);
      await settingsRepo.setTema('gelap');
      await settingsRepo.setAutoLockSecond(60);
      await settingsRepo.setOnboardingDone(true);
      await settingsRepo.setPermissionRequested(true);
      await settingsRepo.setFingerprintBackup('sidik-lama');

      final payload = await buildService(
        MockClient((_) async => http.Response('{}', 200)),
      ).payload();

      final settings = payload['settings']! as Map<String, String>;
      expect(settings['tema'], 'gelap');
      expect(settings['auto_lock_detik'], '60');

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
    await settings.setTema('terang');

    await buildService(MockClient((_) async => http.Response('{}', 200)))
        .restore({
          'schemaVersion': versionSchemaBackup,
          'transactions': <Object?>[],
          'settings': {'tema': 'gelap', 'auto_lock_detik': '120'},
        });

    expect(await settings.tema(), 'gelap');
    expect(await settings.autoLockSecond(), 120);
  });

  test('cadangan versi 1 tanpa settings tetap bisa dipulihkan', () async {
    final settings = SettingsRepository(db);
    await settings.setTema('terang');

    await buildService(MockClient((_) async => http.Response('{}', 200)))
        .restore({'schemaVersion': 1, 'transactions': <Object?>[]});

    // There is no settings section: local preferences are left as is.
    expect(await settings.tema(), 'terang');
  });

  group('kegagalan permanen', () {
    /// A server that rejects every request with a certain code.
    MockClient refuse(int status) =>
        MockClient((_) async => http.Response('{}', status));

    /// One transaction so that the contents of the database are considered worthy of being backed up.
    /// Without this `cadangkan` skips sending (database is empty).
    Future<void> availableTransaction() async {
      final walletId = await walletBaru();
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 1000,
        walletId: walletId,
        categoryId: await categoryFirst(TransactionType.expense),
        terjadiPada: DateTime(2026, 3, 10),
      );
    }

    test('token ditolak dicatat supaya terlihat di Pengaturan', () async {
      final settings = SettingsRepository(db);
      await availableTransaction();

      await expectLater(
        buildService(refuse(401)).backup(kunci: await keyUji()),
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
        buildService(refuse(500)).backup(kunci: await keyUji()),
        throwsA(isA<RemoteBackupFailure>()),
      );

      expect(
        await settings.backupFailed(),
        isNull,
        reason: 'server bermasalah sesaat bukan urusan pengguna',
      );
    });

    test('cadangan yang berhasil menghapus catatan lama', () async {
      final settings = SettingsRepository(db);
      await availableTransaction();
      await settings.setBackupFailed(
        'Token cadangan salah atau tidak berlaku.',
      );

      await buildService(MockClient((_) async => http.Response('{}', 200)))
          .backup(kunci: await keyUji());

      expect(await settings.backupFailed(), isNull);
    });
  });

  group('pratinjau pemulihan', () {
    test('menghitung isi tanpa menyentuh data lokal', () async {
      await walletBaru('Tunai');
      await walletBaru('Jago');
      await transaction.save(
        tipe: TransactionType.expense,
        nominal: 25000,
        walletId: (await db.select(db.wallets).get()).first.id,
        categoryId: await categoryFirst(TransactionType.expense),
        terjadiPada: DateTime(2026, 3, 10),
      );
      final before = (await db.select(db.transactions).get()).length;

      final isi = {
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
      final envelope = await innerEnvelope(isi);

      final serviceUji = buildService(
        MockClient((_) async => http.Response(jsonEncode(envelope), 200)),
      );
      final preview = await serviceUji.openPreview(
        const BackupInfo(id: 'c1'),
        pin: '123456',
        bahan: _bahanUji,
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
      await walletBaru('Tunai');
      final isi = {
        'schemaVersion': versionSchemaBackup,
        'transactions': <Object?>[],
        'wallets': <Object?>[],
        'categories': <Object?>[],
        'savingGoals': <Object?>[],
        'savingContributions': <Object?>[],
        'transfers': <Object?>[],
      };
      final envelope = await innerEnvelope(isi);
      final serviceUji = buildService(
        MockClient((_) async => http.Response(jsonEncode(envelope), 200)),
      );

      final preview = await serviceUji.openPreview(
        const BackupInfo(id: 'c1'),
        pin: '123456',
        bahan: _bahanUji,
      );
      await serviceUji.applyPreview(preview);

      expect(await db.select(db.wallets).get(), isEmpty);
    });
    test('muatan lokal bisa dipakai untuk membatalkan pemulihan', () async {
      await walletBaru('Tunai');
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
              'nama': 'Tunai',
              'tipe': WalletType.cash,
              'saldo_awal': 0,
              'ikon': 'wallet',
              'warna': 1,
              'urutan': 0,
              'diarsipkan': false,
              'dibuat_pada': 1,
              'diubah_pada': 1,
              'dihapus_pada': null,
            },
          ],
      'categories': [
        {
          'id': 'k1',
          'nama': 'Makan',
          'tipe': TransactionType.expense,
          'ikon': 'label',
          'warna': 1,
          'urutan': 0,
          'bawaan': false,
          'dibuat_pada': 1,
          'diubah_pada': 1,
          'dihapus_pada': null,
        },
      ],
      'transactions': [
        transaction ??
            {
              'id': 't1',
              'tipe': TransactionType.expense,
              'nominal': 1000,
              'wallet_id': 'w1',
              'category_id': 'k1',
              'catatan': null,
              'terjadi_pada': 1,
              'sumber': TransactionSource.manual,
              'dibuat_pada': 1,
              'diubah_pada': 1,
              'dihapus_pada': null,
            },
      ],
      'transfers': [?transfer],
      'savingGoals': [?target],
      'savingContributions': <Object?>[],
      'settings': <String, String>{},
    };

    Future<void> refuse(Map<String, Object?> isi, String cause) async {
      // Local data is prepared first, then ensured that it has not changed.
      await walletBaru('Tunai');
      final before = (await db.select(db.wallets).get()).length;

      await expectLater(
        buildService(normal()).restore(isi as Map<String, dynamic>),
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
            'tipe': TransactionType.expense,
            'nominal': 0,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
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
            'tipe': TransactionType.expense,
            'nominal': -500,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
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
            'tipe': 'transfer',
            'nominal': 1000,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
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
            'tipe': TransactionType.expense,
            'nominal': 1000,
            'wallet_id': 'tidak-ada',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
          },
        ),
        'dompet',
      );
    });

    test('jenis kategori yang tidak cocok ditolak', () async {
      // Income categories are used for expenditure transactions: reports
      // category will enter the nominal into the wrong column.
      final isi = payload(
        transaction: {
          'id': 't1',
          'tipe': TransactionType.income,
          'nominal': 1000,
          'wallet_id': 'w1',
          'category_id': 'k1',
          'terjadi_pada': 1,
          'dibuat_pada': 1,
          'diubah_pada': 1,
        },
      );
      await refuse(isi, 'kategori');
    });

    test('transfer ke dompet yang sama ditolak', () async {
      await refuse(
        payload(
          transfer: {
            'id': 'tr1',
            'dari_wallet_id': 'w1',
            'ke_wallet_id': 'w1',
            'nominal': 1000,
            'catatan': null,
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
            'dihapus_pada': null,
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
            'nama': 'Liburan',
            'target_nominal': 0,
            'tenggat': null,
            'ikon': 'savings',
            'warna': 1,
            'tercapai_pada': null,
            'dibuat_pada': 1,
            'diubah_pada': 1,
            'dihapus_pada': null,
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
      ).save(nama: 'Liburan', targetNominal: 500000, ikon: 'savings', warna: 1);
      // Funds must be there first: spending from savings is not allowed
      // exceeds the funds collected.
      await GoalRepository(db).addFund(goalId: goalId, nominal: 100000);
      await TransactionRepository(db).save(
        tipe: TransactionType.expense,
        nominal: 25000,
        goalId: goalId,
        categoryId: await categoryFirst(TransactionType.expense),
        terjadiPada: DateTime(2026, 3, 10),
      );

      final service = buildService(normal());
      final isi = await service.payload();
      final row = (isi['transactions']! as List).single as Map;
      expect(row['goal_id'], goalId);
      expect(row['wallet_id'], isNull);

      // Restore to a cleared database: the savings source remains.
      await db.deleteEntireData();
      await service.restore(isi);

      final recovered = (await db.select(db.transactions).get()).single;
      expect(recovered.goalId, goalId);
      expect(recovered.walletId, isNull);
    });

    test('cadangan dengan dua sumber dana ditolak', () async {
      final isi = payload(
        transaction: {
          'id': 't1',
          'tipe': TransactionType.expense,
          'nominal': 1000,
          'wallet_id': 'w1',
          'goal_id': 'g1',
          'category_id': 'k1',
          'terjadi_pada': 1,
          'dibuat_pada': 1,
          'diubah_pada': 1,
        },
      );
      await refuse(isi, 'sumber dana');
    });
  });
}
