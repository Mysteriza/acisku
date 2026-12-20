import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/categories/data/category_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Note history is used in two ways: quick fill under the notes column, and
/// category learning resources. The source is the transaction table itself, and the list
/// separated by type so that Expenditures, Inputs and Transfers never occur
/// mixed.
void main() {
  late AppDatabase db;
  late TransactionRepository transaction;
  late String cash;
  late String jago;
  late String categoryEat;
  late String categoryTransport;
  late String categorySalary;

  setUp(() async {
    db = AppDatabase.memory();
    transaction = TransactionRepository(db);
    final wallet = WalletRepository(db);
    cash = await wallet.save(
      name: 'Tunai',
      type: WalletType.cash,
      initialBalance: 0,
      icon: 'wallet',
      color: 0xFF1E6B4E,
    );
    jago = await wallet.save(
      name: 'Bank Jago',
      type: WalletType.bank,
      initialBalance: 0,
      icon: 'bank',
      color: 0xFF1E6B4E,
    );
    final category = CategoryRepository(db);
    categoryEat = await category.save(
      name: 'Makan & Minum',
      type: TransactionType.expense,
      icon: 'restaurant',
      color: 0xFFB4553C,
    );
    categoryTransport = await category.save(
      name: 'Transportasi',
      type: TransactionType.expense,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    );
    categorySalary = await category.save(
      name: 'Gaji',
      type: TransactionType.income,
      icon: 'payments',
      color: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<void> record(
    String note,
    DateTime time, {
    String? category,
    String type = TransactionType.expense,
  }) => transaction.save(
    type: type,
    amount: 15000,
    walletId: cash,
    categoryId:
        category ??
        (type == TransactionType.income ? categorySalary : categoryEat),
    note: note,
    occurredAt: time,
  );

  Future<void> move(String note, DateTime time) => transaction.saveTransfer(
    fromWalletId: cash,
    toWalletId: jago,
    amount: 50000,
    note: note,
    occurredAt: time,
  );

  Future<List<String>> listNote(String type, {String? category}) async {
    final results = await transaction
        .watchNoteHistory(type: type, categoryId: category)
        .first;
    return [for (final c in results) c.note];
  }

  test('note sama tidak diduplikasi dan diurutkan dari yang terbaru', () async {
    final basic = DateTime(2026, 10, 20, 9);
    await record('Ayam Sabana', basic);
    await record('Kopi Kenangan', basic.add(const Duration(hours: 1)));
    await record('Ayam Sabana', basic.add(const Duration(hours: 2)));

    expect(await listNote(TransactionType.expense), [
      'Ayam Sabana',
      'Kopi Kenangan',
    ]);
  });

  test('kategori yang dipelajari adalah kategori pemakaian terakhir', () async {
    final basic = DateTime(2026, 10, 20, 9);
    // The same note was once recorded under two different categories; which is used
    // to learn it must be the most recent.
    await record('Kwetiau', basic, category: categoryTransport);
    await record(
      'Kwetiau',
      basic.add(const Duration(hours: 2)),
      category: categoryEat,
    );

    final results = await transaction
        .watchNoteHistory(type: TransactionType.expense)
        .first;

    expect(results.single.note, 'Kwetiau');
    expect(results.single.categoryId, categoryEat);
  });

  test('saringan kategori mempersempit daftar', () async {
    final basic = DateTime(2026, 10, 20, 9);
    await record('Bensin', basic, category: categoryTransport);
    await record('Kwetiau', basic.add(const Duration(hours: 1)));

    expect(await listNote(TransactionType.expense), ['Kwetiau', 'Bensin']);
    expect(await listNote(TransactionType.expense, category: categoryEat), [
      'Kwetiau',
    ]);
  });

  test('note kosong dan transaksi terhapus tidak ditawarkan', () async {
    final basic = DateTime(2026, 10, 20, 9);
    await record('Bensin', basic, category: categoryTransport);
    await record('   ', basic.add(const Duration(minutes: 1)));

    final idErased = await transaction.save(
      type: TransactionType.expense,
      amount: 20000,
      walletId: cash,
      categoryId: categoryEat,
      note: 'Sudah dihapus',
      occurredAt: basic.add(const Duration(minutes: 2)),
    );
    await transaction.delete(idErased);

    expect(await listNote(TransactionType.expense), ['Bensin']);
  });

  test('daftar dibatasi lima puluh note terbaru', () async {
    final basic = DateTime(2026, 10, 1, 8);
    for (var i = 0; i < 60; i++) {
      await record('Catatan $i', basic.add(Duration(minutes: i)));
    }

    final results = await transaction
        .watchNoteHistory(type: TransactionType.expense)
        .first;

    expect(results, hasLength(50));
    expect(results.first.note, 'Catatan 59');
  });

  group('pemisahan per jenis', () {
    test('note pengeluaran tidak muncul di pemasukan', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Kwetiau', basic);
      await record(
        'Gaji Oktober',
        basic.add(const Duration(hours: 1)),
        type: TransactionType.income,
      );

      expect(await listNote(TransactionType.expense), ['Kwetiau']);
      expect(await listNote(TransactionType.income), ['Gaji Oktober']);
    });

    test('teks yang sama di dua jenis tetap dua entri terpisah', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Bonus', basic);
      await record(
        'Bonus',
        basic.add(const Duration(hours: 1)),
        type: TransactionType.income,
        category: categorySalary,
      );

      expect(await listNote(TransactionType.expense), ['Bonus']);
      expect(await listNote(TransactionType.income), ['Bonus']);
      expect(
        await transaction.amountNote('Bonus', type: TransactionType.expense),
        1,
      );
      expect(
        await transaction.amountNote('Bonus', type: TransactionType.income),
        1,
      );
    });

    test(
      'note transfer diambil dari tabel transfers, tanpa kategori',
      () async {
        final basic = DateTime(2026, 10, 20, 9);
        await record('Kwetiau', basic);
        await move('Pindah ke Jago', basic.add(const Duration(hours: 1)));

        final results = await transaction
            .watchNoteHistory(type: TransactionRepository.typeTransfer)
            .first;

        expect(results.single.note, 'Pindah ke Jago');
        expect(results.single.categoryId, isNull);
        // And it doesn't leak to other types.
        expect(await listNote(TransactionType.expense), ['Kwetiau']);
      },
    );

    test('mengubah note hanya menyentuh jenisnya sendiri', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Bonus', basic);
      await record(
        'Bonus',
        basic.add(const Duration(hours: 1)),
        type: TransactionType.income,
        category: categorySalary,
      );

      final amount = await transaction.replaceNote(
        previous: 'Bonus',
        fresh: 'Bonus Proyek',
        type: TransactionType.income,
      );

      expect(amount, 1);
      expect(await listNote(TransactionType.income), ['Bonus Proyek']);
      expect(await listNote(TransactionType.expense), ['Bonus']);
    });

    test('menghapus note hanya menyentuh jenisnya sendiri', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Bonus', basic);
      await record(
        'Bonus',
        basic.add(const Duration(hours: 1)),
        type: TransactionType.income,
        category: categorySalary,
      );

      await transaction.deleteNote('Bonus', type: TransactionType.expense);

      expect(await listNote(TransactionType.expense), isEmpty);
      expect(await listNote(TransactionType.income), ['Bonus']);
    });

    test('mengubah note transfer hanya menyentuh tabel transfers', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Pindah dana', basic);
      await move('Pindah dana', basic.add(const Duration(hours: 1)));

      final amount = await transaction.replaceNote(
        previous: 'Pindah dana',
        fresh: 'Isi Jago',
        type: TransactionRepository.typeTransfer,
      );

      expect(amount, 1);
      expect(await listNote(TransactionRepository.typeTransfer), ['Isi Jago']);
      expect(await listNote(TransactionType.expense), ['Pindah dana']);
    });
  });

  group('kelola note', () {
    test('mengubah note mengganti teks di semua baris jenis itu', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Kwetiaw', basic);
      await record('Kwetiaw', basic.add(const Duration(hours: 1)));
      await record('Bensin', basic.add(const Duration(hours: 2)));

      final amount = await transaction.replaceNote(
        previous: 'Kwetiaw',
        fresh: 'Kwetiau',
        type: TransactionType.expense,
      );

      expect(amount, 2);
      expect(await listNote(TransactionType.expense), ['Bensin', 'Kwetiau']);
    });

    test(
      'mengubah note tidak menyentuh amount, dompet, atau kategori',
      () async {
        final basic = DateTime(2026, 10, 20, 9);
        final id = await transaction.save(
          type: TransactionType.expense,
          amount: 17000,
          walletId: cash,
          categoryId: categoryEat,
          note: 'Kwetiaw',
          occurredAt: basic,
        );

        await transaction.replaceNote(
          previous: 'Kwetiaw',
          fresh: 'Kwetiau',
          type: TransactionType.expense,
        );

        final row = await transaction.searchOne(id);
        expect(row!.note, 'Kwetiau');
        expect(row.amount, 17000);
        expect(row.walletId, cash);
        expect(row.categoryId, categoryEat);
        expect(row.occurredAt, basic.millisecondsSinceEpoch);
      },
    );

    test('mengosongkan teks saat diubah berarti note itu hilang', () async {
      await record('Sementara', DateTime(2026, 10, 20, 9));

      final amount = await transaction.replaceNote(
        previous: 'Sementara',
        fresh: '   ',
        type: TransactionType.expense,
      );

      expect(amount, 1);
      expect(await listNote(TransactionType.expense), isEmpty);
    });

    test('menghapus note mengosongkan teks tanpa menghapus barisnya', () async {
      final basic = DateTime(2026, 10, 20, 9);
      final id = await transaction.save(
        type: TransactionType.expense,
        amount: 17000,
        walletId: cash,
        categoryId: categoryEat,
        note: 'Kwetiaw',
        occurredAt: basic,
      );
      await record('Kwetiaw', basic.add(const Duration(hours: 1)));

      expect(
        await transaction.amountNote('Kwetiaw', type: TransactionType.expense),
        2,
      );
      final amount = await transaction.deleteNote(
        'Kwetiaw',
        type: TransactionType.expense,
      );

      expect(amount, 2);
      expect((await transaction.searchOne(id))!.note, isNull);
      expect(await listNote(TransactionType.expense), isEmpty);
    });

    test('hitungan pemakaian hanya menghitung baris aktif', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Kwetiaw', basic);
      final id = await transaction.save(
        type: TransactionType.expense,
        amount: 20000,
        walletId: cash,
        categoryId: categoryEat,
        note: 'Kwetiaw',
        occurredAt: basic.add(const Duration(hours: 1)),
      );
      await transaction.delete(id);

      expect(
        await transaction.amountNote('Kwetiaw', type: TransactionType.expense),
        1,
      );
    });
  });
}
