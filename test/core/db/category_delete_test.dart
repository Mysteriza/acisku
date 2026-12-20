import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Default categories can now be deleted, and deleted ones disappear from the list
/// active without deleting the transaction history.
void main() {
  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = CategoryRepository(db);
  });

  tearDown(() => db.close());

  test('kategori default_value bisa dihapus', () async {
    final before = await repo.watchAll().first;
    final defaultValue = before.firstWhere((k) => k.defaultValue);

    await repo.delete(defaultValue.id);

    final after = await repo.watchAll().first;
    expect(after.any((k) => k.id == defaultValue.id), isFalse);
    expect(after, isNotEmpty, reason: 'kategori lain tidak ikut terhapus');
  });

  test('kategori buatan pengguna bisa dihapus', () async {
    final id = await repo.save(
      name: 'Kopi',
      type: TransactionType.expense,
      icon: 'coffee',
      color: 0xFF1E6B4E,
    );

    await repo.delete(id);

    final after = await repo.watchAll().first;
    expect(after.any((k) => k.id == id), isFalse);
  });

  test('name kategori yang dihapus boleh dipakai lagi', () async {
    final id = await repo.save(
      name: 'Kopi',
      type: TransactionType.expense,
      icon: 'coffee',
      color: 0xFF1E6B4E,
    );
    await repo.delete(id);

    expect(await repo.nameUsed('Kopi', TransactionType.expense), isFalse);
  });

  test(
    'riwayat transaksi tetap menampilkan name kategori yang dihapus',
    () async {
      final walletId = await WalletRepository(db).save(
        name: 'Tunai',
        type: WalletType.cash,
        initialBalance: 0,
        icon: 'wallet',
        color: 0xFF1E6B4E,
      );
      final category = await repo.save(
        name: 'Kopi',
        type: TransactionType.expense,
        icon: 'coffee',
        color: 0xFF1E6B4E,
      );
      final transaction = TransactionRepository(db);
      final time = DateTime(2026, 10, 26, 9);
      await transaction.save(
        type: TransactionType.expense,
        amount: 18000,
        walletId: walletId,
        categoryId: category,
        occurredAt: time,
      );

      await repo.delete(category);

      final row = await transaction.watchDay(time).first;
      expect(row.single.category.name, 'Kopi');
    },
  );
}
