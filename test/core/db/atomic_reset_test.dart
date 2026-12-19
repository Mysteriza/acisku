import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

/// Two paths that used to be able to destroy money numbers without a trace:
/// 1. "Reset entire record" runs seven separate `delete`, so process
///    the dead among them leave a half-erased state.
/// 2. Transfers to the same wallet are accepted by the repository because of the UI alone
///    reject it.
void main() {
  late AppDatabase db;
  late WalletRepository wallet;
  late TransactionRepository transaction;

  setUp(() async {
    db = AppDatabase.memory();
    wallet = WalletRepository(db);
    transaction = TransactionRepository(db);
  });

  tearDown(() => db.close());

  Future<void> isiExample() async {
    final w1 = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 100000,
      ikon: 'wallet',
      warna: 1,
    );
    final w2 = await wallet.save(
      nama: 'Jago',
      tipe: WalletType.bank,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );
    final category =
        await (db.select(db.categories)
              ..where((c) => c.tipe.equals(TransactionType.expense))
              ..limit(1))
            .getSingle();

    await transaction.save(
      tipe: TransactionType.expense,
      nominal: 25000,
      walletId: w1,
      categoryId: category.id,
      terjadiPada: DateTime(2026, 3, 10),
    );
    await transaction.saveTransfer(
      dariWalletId: w1,
      keWalletId: w2,
      nominal: 10000,
      terjadiPada: DateTime(2026, 3, 11),
    );
    await db
        .into(db.savingGoals)
        .insert(
          SavingGoalsCompanion.insert(
            id: 'g1',
            nama: 'Liburan',
            targetNominal: 500000,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
    await db
        .into(db.savingContributions)
        .insert(
          SavingContributionsCompanion.insert(
            id: 'c1',
            goalId: 'g1',
            walletId: Value(w1),
            nominal: 50000,
            terjadiPada: 1,
            dibuatPada: 1,
            diubahPada: 1,
          ),
        );
  }

  test('reset mengosongkan seluruh tabel data', () async {
    await isiExample();
    expect(await db.select(db.transactions).get(), isNotEmpty);

    await db.deleteEntireData();

    for (final amount in [
      (await db.select(db.savingContributions).get()).length,
      (await db.select(db.transactions).get()).length,
      (await db.select(db.transfers).get()).length,
      (await db.select(db.savingGoals).get()).length,
      (await db.select(db.categories).get()).length,
      (await db.select(db.wallets).get()).length,
      (await db.select(db.appMeta).get()).length,
    ]) {
      expect(amount, 0);
    }
  });

  test('reset yang gagal di tengah tidak menghapus apa pun', () async {
    await isiExample();
    final transactionStart = (await db.select(db.transactions).get()).length;
    final walletStart = (await db.select(db.wallets).get()).length;

    // Category deletion was forced to fail, right after the other tables
    // it should have been deleted. Without a single transaction, transaction and deposit
    // will be lost while the wallet is still there.
    await db.customStatement(
      'CREATE TRIGGER gagal_hapus BEFORE DELETE ON categories '
      "BEGIN SELECT RAISE(ABORT, 'uji'); END",
    );

    await expectLater(db.deleteEntireData(), throwsA(isA<SqliteException>()));

    expect(await db.select(db.transactions).get(), hasLength(transactionStart));
    expect(await db.select(db.wallets).get(), hasLength(walletStart));
    expect(await db.select(db.savingContributions).get(), hasLength(1));
  });

  test('transfer ke dompet yang sama ditolak repository', () async {
    final id = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );

    await expectLater(
      transaction.saveTransfer(
        dariWalletId: id,
        keWalletId: id,
        nominal: 1000,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.transfers).get(), isEmpty);
  });

  test('transfer bernominal nol ditolak repository', () async {
    final a = await wallet.save(
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );
    final b = await wallet.save(
      nama: 'Jago',
      tipe: WalletType.bank,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 1,
    );

    await expectLater(
      transaction.saveTransfer(
        dariWalletId: a,
        keWalletId: b,
        nominal: 0,
        terjadiPada: DateTime(2026, 3, 10),
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.transfers).get(), isEmpty);
  });
}
