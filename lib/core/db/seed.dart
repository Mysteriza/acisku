import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../db/app_database.dart';
import 'tables.dart';

/// The category name used when the wallet balance is adjusted.
///
/// One name for two types: category stores one `tipe`, whereas
/// adjustments can increase **or** decrease the balance. Same pattern already
/// is used "Other", which is also present in both types.
const String categoryUpdateBalance = 'Update Saldo';

/// Default categories, seeded once when the database is created.
///
/// Colors are chosen from the `DESIGN.md` palette so that the report card remains harmonious.
/// There are no built-in wallets, transactions, or savings targets.
Future<void> seedCategoryDefault(AppDatabase db) async {
  const uuid = Uuid();
  final now = DateTime.now().millisecondsSinceEpoch;

  final data = <({String nama, String tipe, String ikon, int warna})>[
    // Expenditure
    (
      nama: 'Makan & Minum',
      tipe: TransactionType.expense,
      ikon: 'restaurant',
      warna: 0xFFB4553C,
    ),
    (
      nama: 'Transportasi',
      tipe: TransactionType.expense,
      ikon: 'directions_car',
      warna: 0xFF1E6B4E,
    ),
    (
      nama: 'Belanja',
      tipe: TransactionType.expense,
      ikon: 'shopping_bag',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Tagihan',
      tipe: TransactionType.expense,
      ikon: 'receipt_long',
      warna: 0xFFA93B32,
    ),
    (
      nama: 'Kesehatan',
      tipe: TransactionType.expense,
      ikon: 'medical_services',
      warna: 0xFF17513C,
    ),
    (
      nama: 'Hiburan',
      tipe: TransactionType.expense,
      ikon: 'movie',
      warna: 0xFF5C6A62,
    ),
    (
      nama: 'Pendidikan',
      tipe: TransactionType.expense,
      ikon: 'school',
      warna: 0xFF1E6B4E,
    ),
    (
      nama: 'Rumah',
      tipe: TransactionType.expense,
      ikon: 'home',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Lainnya',
      tipe: TransactionType.expense,
      ikon: 'more_horiz',
      warna: 0xFF5C6A62,
    ),
    // Income
    (
      nama: 'Gaji',
      tipe: TransactionType.income,
      ikon: 'payments',
      warna: 0xFF1E6B4E,
    ),
    (
      nama: 'Bonus',
      tipe: TransactionType.income,
      ikon: 'card_giftcard',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Investasi',
      tipe: TransactionType.income,
      ikon: 'trending_up',
      warna: 0xFF17513C,
    ),
    (
      nama: 'Hadiah',
      tipe: TransactionType.income,
      ikon: 'redeem',
      warna: 0xFF2A8462,
    ),
    (
      nama: 'Lainnya',
      tipe: TransactionType.income,
      ikon: 'more_horiz',
      warna: 0xFF5C6A62,
    ),
    // Wallet balance adjustment, both ways.
    (
      nama: categoryUpdateBalance,
      tipe: TransactionType.expense,
      ikon: 'sync',
      warna: 0xFF3F6B7D,
    ),
    (
      nama: categoryUpdateBalance,
      tipe: TransactionType.income,
      ikon: 'sync',
      warna: 0xFF3F6B7D,
    ),
  ];

  await db.batch((batch) {
    batch.insertAll(db.categories, [
      for (var i = 0; i < data.length; i++)
        CategoriesCompanion.insert(
          id: uuid.v4(),
          nama: data[i].nama,
          tipe: data[i].tipe,
          ikon: data[i].ikon,
          warna: data[i].warna,
          urutan: Value(i),
          bawaan: const Value(true),
          dibuatPada: now,
          diubahPada: now,
        ),
    ]);
  });
}

/// Add the category [UpdateBalance category] to the existing database.
///
/// Called during migration: the old installation is already filled in the default version categories
/// before, so new categories would never appear without this step.
/// Existing categories are skipped, so that the migration is safe to carry out repeatedly.
Future<void> addCategoryUpdateBalance(AppDatabase db) async {
  const uuid = Uuid();
  final now = DateTime.now().millisecondsSinceEpoch;
  final available = await db.select(db.categories).get();

  for (final tipe in [TransactionType.expense, TransactionType.income]) {
    final alreadyAvailable = available.any(
      (k) => k.tipe == tipe && k.nama == categoryUpdateBalance,
    );
    if (alreadyAvailable) continue;

    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: uuid.v4(),
            nama: categoryUpdateBalance,
            tipe: tipe,
            ikon: 'sync',
            warna: 0xFF3F6B7D,
            urutan: Value(available.where((k) => k.tipe == tipe).length),
            bawaan: const Value(true),
            dibuatPada: now,
            diubahPada: now,
          ),
        );
  }
}
