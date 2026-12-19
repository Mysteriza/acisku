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
      nama: 'Tunai',
      tipe: WalletType.cash,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
    jago = await wallet.save(
      nama: 'Bank Jago',
      tipe: WalletType.bank,
      saldoAwal: 0,
      ikon: 'bank',
      warna: 0xFF1E6B4E,
    );
    final category = CategoryRepository(db);
    categoryEat = await category.save(
      nama: 'Makan & Minum',
      tipe: TransactionType.expense,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    );
    categoryTransport = await category.save(
      nama: 'Transportasi',
      tipe: TransactionType.expense,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    );
    categorySalary = await category.save(
      nama: 'Gaji',
      tipe: TransactionType.income,
      ikon: 'payments',
      warna: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<void> record(
    String catatan,
    DateTime time, {
    String? category,
    String tipe = TransactionType.expense,
  }) => transaction.save(
    tipe: tipe,
    nominal: 15000,
    walletId: cash,
    categoryId:
        category ??
        (tipe == TransactionType.income ? categorySalary : categoryEat),
    catatan: catatan,
    terjadiPada: time,
  );

  Future<void> move(String catatan, DateTime time) => transaction.saveTransfer(
    dariWalletId: cash,
    keWalletId: jago,
    nominal: 50000,
    catatan: catatan,
    terjadiPada: time,
  );

  Future<List<String>> listNote(String tipe, {String? category}) async {
    final results = await transaction
        .watchNoteHistory(tipe: tipe, categoryId: category)
        .first;
    return [for (final c in results) c.catatan];
  }

  test(
    'catatan sama tidak diduplikasi dan diurutkan dari yang terbaru',
    () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Ayam Sabana', basic);
      await record('Kopi Kenangan', basic.add(const Duration(hours: 1)));
      await record('Ayam Sabana', basic.add(const Duration(hours: 2)));

      expect(await listNote(TransactionType.expense), [
        'Ayam Sabana',
        'Kopi Kenangan',
      ]);
    },
  );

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
        .watchNoteHistory(tipe: TransactionType.expense)
        .first;

    expect(results.single.catatan, 'Kwetiau');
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

  test('catatan kosong dan transaksi terhapus tidak ditawarkan', () async {
    final basic = DateTime(2026, 10, 20, 9);
    await record('Bensin', basic, category: categoryTransport);
    await record('   ', basic.add(const Duration(minutes: 1)));

    final idErased = await transaction.save(
      tipe: TransactionType.expense,
      nominal: 20000,
      walletId: cash,
      categoryId: categoryEat,
      catatan: 'Sudah dihapus',
      terjadiPada: basic.add(const Duration(minutes: 2)),
    );
    await transaction.delete(idErased);

    expect(await listNote(TransactionType.expense), ['Bensin']);
  });

  test('daftar dibatasi lima puluh catatan terbaru', () async {
    final basic = DateTime(2026, 10, 1, 8);
    for (var i = 0; i < 60; i++) {
      await record('Catatan $i', basic.add(Duration(minutes: i)));
    }

    final results = await transaction
        .watchNoteHistory(tipe: TransactionType.expense)
        .first;

    expect(results, hasLength(50));
    expect(results.first.catatan, 'Catatan 59');
  });

  group('pemisahan per jenis', () {
    test('catatan pengeluaran tidak muncul di pemasukan', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Kwetiau', basic);
      await record(
        'Gaji Oktober',
        basic.add(const Duration(hours: 1)),
        tipe: TransactionType.income,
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
        tipe: TransactionType.income,
        category: categorySalary,
      );

      expect(await listNote(TransactionType.expense), ['Bonus']);
      expect(await listNote(TransactionType.income), ['Bonus']);
      expect(
        await transaction.amountNote('Bonus', tipe: TransactionType.expense),
        1,
      );
      expect(
        await transaction.amountNote('Bonus', tipe: TransactionType.income),
        1,
      );
    });

    test(
      'catatan transfer diambil dari tabel transfers, tanpa kategori',
      () async {
        final basic = DateTime(2026, 10, 20, 9);
        await record('Kwetiau', basic);
        await move('Pindah ke Jago', basic.add(const Duration(hours: 1)));

        final results = await transaction
            .watchNoteHistory(tipe: TransactionRepository.typeTransfer)
            .first;

        expect(results.single.catatan, 'Pindah ke Jago');
        expect(results.single.categoryId, isNull);
        // And it doesn't leak to other types.
        expect(await listNote(TransactionType.expense), ['Kwetiau']);
      },
    );

    test('mengubah catatan hanya menyentuh jenisnya sendiri', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Bonus', basic);
      await record(
        'Bonus',
        basic.add(const Duration(hours: 1)),
        tipe: TransactionType.income,
        category: categorySalary,
      );

      final amount = await transaction.replaceNote(
        lama: 'Bonus',
        baru: 'Bonus Proyek',
        tipe: TransactionType.income,
      );

      expect(amount, 1);
      expect(await listNote(TransactionType.income), ['Bonus Proyek']);
      expect(await listNote(TransactionType.expense), ['Bonus']);
    });

    test('menghapus catatan hanya menyentuh jenisnya sendiri', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Bonus', basic);
      await record(
        'Bonus',
        basic.add(const Duration(hours: 1)),
        tipe: TransactionType.income,
        category: categorySalary,
      );

      await transaction.deleteNote('Bonus', tipe: TransactionType.expense);

      expect(await listNote(TransactionType.expense), isEmpty);
      expect(await listNote(TransactionType.income), ['Bonus']);
    });

    test('mengubah catatan transfer hanya menyentuh tabel transfers', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Pindah dana', basic);
      await move('Pindah dana', basic.add(const Duration(hours: 1)));

      final amount = await transaction.replaceNote(
        lama: 'Pindah dana',
        baru: 'Isi Jago',
        tipe: TransactionRepository.typeTransfer,
      );

      expect(amount, 1);
      expect(await listNote(TransactionRepository.typeTransfer), ['Isi Jago']);
      expect(await listNote(TransactionType.expense), ['Pindah dana']);
    });
  });

  group('kelola catatan', () {
    test('mengubah catatan mengganti teks di semua baris jenis itu', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Kwetiaw', basic);
      await record('Kwetiaw', basic.add(const Duration(hours: 1)));
      await record('Bensin', basic.add(const Duration(hours: 2)));

      final amount = await transaction.replaceNote(
        lama: 'Kwetiaw',
        baru: 'Kwetiau',
        tipe: TransactionType.expense,
      );

      expect(amount, 2);
      expect(await listNote(TransactionType.expense), ['Bensin', 'Kwetiau']);
    });

    test(
      'mengubah catatan tidak menyentuh nominal, dompet, atau kategori',
      () async {
        final basic = DateTime(2026, 10, 20, 9);
        final id = await transaction.save(
          tipe: TransactionType.expense,
          nominal: 17000,
          walletId: cash,
          categoryId: categoryEat,
          catatan: 'Kwetiaw',
          terjadiPada: basic,
        );

        await transaction.replaceNote(
          lama: 'Kwetiaw',
          baru: 'Kwetiau',
          tipe: TransactionType.expense,
        );

        final row = await transaction.searchOne(id);
        expect(row!.catatan, 'Kwetiau');
        expect(row.nominal, 17000);
        expect(row.walletId, cash);
        expect(row.categoryId, categoryEat);
        expect(row.terjadiPada, basic.millisecondsSinceEpoch);
      },
    );

    test('mengosongkan teks saat diubah berarti catatan itu hilang', () async {
      await record('Sementara', DateTime(2026, 10, 20, 9));

      final amount = await transaction.replaceNote(
        lama: 'Sementara',
        baru: '   ',
        tipe: TransactionType.expense,
      );

      expect(amount, 1);
      expect(await listNote(TransactionType.expense), isEmpty);
    });

    test(
      'menghapus catatan mengosongkan teks tanpa menghapus barisnya',
      () async {
        final basic = DateTime(2026, 10, 20, 9);
        final id = await transaction.save(
          tipe: TransactionType.expense,
          nominal: 17000,
          walletId: cash,
          categoryId: categoryEat,
          catatan: 'Kwetiaw',
          terjadiPada: basic,
        );
        await record('Kwetiaw', basic.add(const Duration(hours: 1)));

        expect(
          await transaction.amountNote(
            'Kwetiaw',
            tipe: TransactionType.expense,
          ),
          2,
        );
        final amount = await transaction.deleteNote(
          'Kwetiaw',
          tipe: TransactionType.expense,
        );

        expect(amount, 2);
        expect((await transaction.searchOne(id))!.catatan, isNull);
        expect(await listNote(TransactionType.expense), isEmpty);
      },
    );

    test('hitungan pemakaian hanya menghitung baris aktif', () async {
      final basic = DateTime(2026, 10, 20, 9);
      await record('Kwetiaw', basic);
      final id = await transaction.save(
        tipe: TransactionType.expense,
        nominal: 20000,
        walletId: cash,
        categoryId: categoryEat,
        catatan: 'Kwetiaw',
        terjadiPada: basic.add(const Duration(hours: 1)),
      );
      await transaction.delete(id);

      expect(
        await transaction.amountNote('Kwetiaw', tipe: TransactionType.expense),
        1,
      );
    });
  });
}
