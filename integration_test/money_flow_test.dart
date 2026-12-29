import 'dart:convert';

import 'package:acisku/core/backup/backup_crypto.dart';
import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/backup/local_backup_storage.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/format/format.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/asset_transfer.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// In-memory local backup folder used by the on-device integration test.
class _MemoryLocalStorage implements LocalBackupStorage {
  final Map<String, String> files = {};
  final Map<String, String> names = {};
  var _counter = 0;

  @override
  Future<String?> pickFolder() async => 'content://acisku/tree/integration';

  @override
  Future<String?> folderName(String uri) async => 'Integration';

  @override
  Future<String> write({
    required String folderUri,
    required String fileName,
    required String content,
  }) async {
    final id = 'content://acisku/document/${++_counter}';
    files[id] = content;
    names[id] = fileName;
    return id;
  }

  @override
  Future<List<LocalBackupFile>> list(String folderUri) async => [
    for (final entry in files.entries)
      LocalBackupFile(
        id: entry.key,
        name: names[entry.key]!,
        modified: DateTime.fromMillisecondsSinceEpoch(_counter),
        size: entry.value.length,
      ),
  ];

  @override
  Future<String> read(String fileUri) async => files[fileUri]!;

  @override
  Future<void> delete(String fileUri) async {
    files.remove(fileUri);
    names.remove(fileUri);
  }
}

class _MemoryTokenStorage implements StorageToken {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async => value = newValue;

  @override
  Future<void> delete() async => value = null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('alur uang lengkap di perangkat: catat, transfer, target, hapus, '
      'backup lokal, dan restore', (tester) async {
    await initializeDateFormatting(kLocaleId);
    final db = AppDatabase.memory();
    addTearDown(db.close);

    final wallets = WalletRepository(db);
    final transactions = TransactionRepository(db);
    final goals = GoalRepository(db);
    final transfers = AssetTransferRepository(db);
    final settings = SettingsRepository(db);
    final categories = await db.select(db.categories).get();
    String categoryId(String name, String type) =>
        categories.firstWhere((k) => k.name == name && k.type == type).id;

    Future<int> walletBalance(String id) async {
      final row = (await db.watchBalanceAll().first).firstWhere(
        (r) => r.walletId == id,
      );
      return row.balance;
    }

    Future<int> goalCollected(String id) async {
      final row = (await goals.watchProgress().first).firstWhere(
        (r) => r.goalId == id,
      );
      return row.collected;
    }

    Future<int> totalWallet() async {
      final rows = await db.watchBalanceAll().first;
      return rows.fold<int>(0, (sum, row) => sum + row.balance);
    }

    Future<int> totalGoal() async {
      final rows = await goals.watchProgress().first;
      return rows.fold<int>(0, (sum, row) => sum + row.collected);
    }

    // 1. Dua dompet awal.
    final mainWallet = await wallets.save(
      name: 'Dompet Utama',
      type: 'cash',
      initialBalance: 1000000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    final reserveWallet = await wallets.save(
      name: 'Tabungan Bank',
      type: 'bank',
      initialBalance: 200000,
      icon: 'account_balance',
      color: 0xFF3F6B7D,
    );
    expect(await walletBalance(mainWallet), 1000000);
    expect(await walletBalance(reserveWallet), 200000);
    final totalBefore = await totalWallet();
    expect(totalBefore, 1200000);

    // 2. Pemasukan dan pengeluaran.
    final incomeId = await transactions.save(
      type: TransactionType.income,
      amount: 2000000,
      walletId: mainWallet,
      categoryId: categoryId('Gaji', TransactionType.income),
      note: 'Gaji bulanan',
      occurredAt: DateTime.now(),
    );
    expect(await walletBalance(mainWallet), 3000000);

    final expenseId = await transactions.save(
      type: TransactionType.expense,
      amount: 250000,
      walletId: mainWallet,
      categoryId: categoryId('Makan & Minum', TransactionType.expense),
      note: 'Belanja makan',
      occurredAt: DateTime.now(),
    );
    expect(await walletBalance(mainWallet), 2750000);

    // 3. Transfer dompet-ke-dompet tidak mengubah total saldo.
    await transfers.transfer(
      from: TransferAccountRef.wallet(mainWallet),
      to: TransferAccountRef.wallet(reserveWallet),
      amount: 500000,
      note: 'Pindah ke bank',
      occurredAt: DateTime.now(),
    );
    expect(await walletBalance(mainWallet), 2250000);
    expect(await walletBalance(reserveWallet), 700000);
    expect(await totalWallet(), 2950000);

    // 4. Dua target tabungan, setoran, penarikan, transfer antar target.
    final holidayGoal = await goals.save(
      name: 'Liburan',
      targetAmount: 1000000,
      icon: 'flight',
      color: 0xFF1E6B4E,
    );
    final emergencyGoal = await goals.save(
      name: 'Dana Darurat',
      targetAmount: 5000000,
      icon: 'health_and_safety',
      color: 0xFF17513C,
    );
    await transfers.transfer(
      from: TransferAccountRef.wallet(mainWallet),
      to: TransferAccountRef.savingGoal(holidayGoal),
      amount: 300000,
      occurredAt: DateTime.now(),
    );
    expect(await walletBalance(mainWallet), 1950000);
    expect(await goalCollected(holidayGoal), 300000);

    await transfers.transfer(
      from: TransferAccountRef.savingGoal(holidayGoal),
      to: TransferAccountRef.wallet(reserveWallet),
      amount: 100000,
      occurredAt: DateTime.now(),
    );
    expect(await goalCollected(holidayGoal), 200000);
    expect(await walletBalance(reserveWallet), 800000);

    await transfers.transfer(
      from: TransferAccountRef.savingGoal(holidayGoal),
      to: TransferAccountRef.savingGoal(emergencyGoal),
      amount: 50000,
      occurredAt: DateTime.now(),
    );
    expect(await goalCollected(holidayGoal), 150000);
    expect(await goalCollected(emergencyGoal), 50000);
    expect(await totalWallet(), 2750000);

    // 5. Tambah dana tanpa dompet dan tarik ke dompet.
    await goals.addFund(goalId: holidayGoal, amount: 100000);
    expect(await goalCollected(holidayGoal), 250000);
    await goals.withdrawFund(
      goalId: holidayGoal,
      walletId: mainWallet,
      amount: 50000,
    );
    expect(await goalCollected(holidayGoal), 200000);
    expect(await walletBalance(mainWallet), 2000000);

    // 6. Pengeluaran dari target ditolak bila melebihi dana, lalu valid dan
    //    dihapus mengembalikan dana target.
    await expectLater(
      transactions.save(
        type: TransactionType.expense,
        amount: 999999999,
        goalId: holidayGoal,
        categoryId: categoryId('Hiburan', TransactionType.expense),
        occurredAt: DateTime.now(),
      ),
      throwsA(isA<FundNotEnoughFailure>()),
    );
    final goalExpense = await transactions.save(
      type: TransactionType.expense,
      amount: 20000,
      goalId: holidayGoal,
      categoryId: categoryId('Hiburan', TransactionType.expense),
      occurredAt: DateTime.now(),
    );
    expect(await goalCollected(holidayGoal), 180000);
    await transactions.delete(goalExpense);
    expect(await goalCollected(holidayGoal), 200000);

    // 7. Hapus transaksi pemasukan mengembalikan saldo dompet.
    await transactions.delete(incomeId);
    expect(await walletBalance(mainWallet), 0);
    await transactions.delete(expenseId);
    expect(await walletBalance(mainWallet), 250000);

    // 8. Backup lokal terenkripsi lalu restore mengembalikan data.
    final local = _MemoryLocalStorage();
    final remote = BackupRemote(
      urlServer: '',
      client: MockClient((_) async => http.Response('{}', 200)),
      storage: _MemoryTokenStorage(),
    );
    final service = BackupService(db, remote, settings, localStorage: local);
    await service.setDestination('local');
    await settings.setLocalBackupFolder('content://acisku/tree/integration');

    final pinSalt = List<int>.generate(16, (i) => i + 1);
    final keySalt = List<int>.generate(16, (i) => i + 20);
    final key = await BackupKey.fromPin(
      '123456',
      pinSalt: pinSalt,
      salt: keySalt,
    );
    final results = await service.backupLocal(key: key);
    expect(results.status, StatusBackup.sent);
    expect(local.files, hasLength(1));
    final envelope = jsonDecode(local.files.values.single) as Map;
    expect(envelope['format'], formatBackupEncrypted);
    expect(envelope['version'], versionEnvelope);
    expect(
      local.files.values.single.contains('Dompet Utama'),
      isFalse,
      reason: 'cadangan lokal tidak boleh berisi JSON polos',
    );

    final savedWalletCount = (await db.select(db.wallets).get()).length;
    final savedGoalCount = (await db.select(db.savingGoals).get()).length;
    final savedTransactionCount =
        (await db.select(db.transactions).get()).length;

    // Ubah data setelah backup; restore harus mengembalikan isi backup.
    await wallets.save(
      name: 'Dompet Sementara',
      type: 'cash',
      initialBalance: 999000,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    expect((await db.select(db.wallets).get()).length, savedWalletCount + 1);

    final latest = await service.backupLatestLocal();
    expect(latest, isNotNull);
    final preview = await service.openPreviewLocal(latest!, pin: '123456');
    expect(preview.amountWallet, savedWalletCount);
    expect(preview.amountTarget, savedGoalCount);
    final restored = await service.applyPreview(preview, fromCloud: false);
    expect(restored.amountTransaction, savedTransactionCount);
    expect((await db.select(db.wallets).get()).length, savedWalletCount);
    expect((await db.select(db.savingGoals).get()).length, savedGoalCount);

    // Validasi akhir: total saldo = dompet + dana target.
    final finalTotal = await totalWallet() + await totalGoal();
    expect(finalTotal, greaterThan(0));
    // ignore: avoid_print
    print(
      'Alur uang lengkap lolos. Total saldo akhir: ${formatRupiah(finalTotal)}',
    );
  });
}
