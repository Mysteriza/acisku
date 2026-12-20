import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

/// `CHECK` at the database level is the final guard: the UI and the repository can
/// just forgot to check, but SQLite doesn't. This test proves the keeper
/// completely plugged in and completely resisted.
void main() {
  late AppDatabase db;
  late String walletId;
  late String categoryOutflow;
  late String categoryInflow;

  setUp(() async {
    db = AppDatabase.memory();
    walletId = 'w1';
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: walletId,
            name: 'Tunai',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    categoryOutflow = 'k1';
    categoryInflow = 'k2';
    for (final (id, type) in [
      (categoryOutflow, TransactionType.expense),
      (categoryInflow, TransactionType.income),
    ]) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: id,
              name: 'Kategori $id',
              type: type,
              icon: 'label',
              color: 1,
              createdAt: 1,
              updatedAt: 1,
            ),
          );
    }
  });

  tearDown(() => db.close());

  Future<int> insert({required int amount, required String type}) {
    return db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'tx$amount$type',
            type: type,
            amount: amount,
            walletId: Value(walletId),
            categoryId: categoryOutflow,
            occurredAt: 1,
            createdAt: 1,
            updatedAt: 1,
          ),
        );
  }

  test('skema memuat CHECK pada transactions dan transfers', () async {
    final row = await db
        .customSelect(
          "SELECT name, sql FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('transactions', 'transfers')",
        )
        .get();

    expect(row, hasLength(2));
    for (final b in row) {
      expect(
        b.read<String>('sql'),
        contains('CHECK'),
        reason: 'tabel ${b.read<String>('name')} harus membawa CHECK',
      );
    }
  });

  test('amount nol ditolak database', () async {
    await expectLater(
      insert(amount: 0, type: TransactionType.expense),
      throwsA(isA<SqliteException>()),
    );
  });

  test('amount negatif ditolak database', () async {
    await expectLater(
      insert(amount: -5000, type: TransactionType.expense),
      throwsA(isA<SqliteException>()),
    );
  });

  test('jenis transaksi asing ditolak database', () async {
    await expectLater(
      insert(amount: 5000, type: 'transfer'),
      throwsA(isA<SqliteException>()),
    );
  });

  test('amount positif dengan jenis yang sah diterima', () async {
    await insert(amount: 5000, type: TransactionType.expense);
    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('transfer ke dompet yang sama ditolak database', () async {
    await expectLater(
      db
          .into(db.transfers)
          .insert(
            TransfersCompanion.insert(
              id: 't1',
              fromWalletId: walletId,
              toWalletId: walletId,
              amount: 1000,
              occurredAt: 1,
              createdAt: 1,
              updatedAt: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('transfer bernominal nol ditolak database', () async {
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w2',
            name: 'Jago',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    await expectLater(
      db
          .into(db.transfers)
          .insert(
            TransfersCompanion.insert(
              id: 't2',
              fromWalletId: walletId,
              toWalletId: 'w2',
              amount: 0,
              occurredAt: 1,
              createdAt: 1,
              updatedAt: 1,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('mengubah amount menjadi nol juga ditolak', () async {
    await insert(amount: 5000, type: TransactionType.expense);
    final id = (await db.select(db.transactions).getSingle()).id;

    await expectLater(
      (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
        const TransactionsCompanion(amount: Value(0)),
      ),
      throwsA(isA<SqliteException>()),
    );
  });
}
