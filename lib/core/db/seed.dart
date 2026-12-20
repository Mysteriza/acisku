import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../db/app_database.dart';
import 'tables.dart';

/// The category name used when the wallet balance is adjusted.
///
/// One name for two types: category stores one `type`, whereas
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

  final data = <({String name, String type, String icon, int color})>[
    // Expenditure
    (
      name: 'Makan & Minum',
      type: TransactionType.expense,
      icon: 'restaurant',
      color: 0xFFB4553C,
    ),
    (
      name: 'Transportasi',
      type: TransactionType.expense,
      icon: 'directions_car',
      color: 0xFF1E6B4E,
    ),
    (
      name: 'Belanja',
      type: TransactionType.expense,
      icon: 'shopping_bag',
      color: 0xFF2A8462,
    ),
    (
      name: 'Tagihan',
      type: TransactionType.expense,
      icon: 'receipt_long',
      color: 0xFFA93B32,
    ),
    (
      name: 'Kesehatan',
      type: TransactionType.expense,
      icon: 'medical_services',
      color: 0xFF17513C,
    ),
    (
      name: 'Hiburan',
      type: TransactionType.expense,
      icon: 'movie',
      color: 0xFF5C6A62,
    ),
    (
      name: 'Pendidikan',
      type: TransactionType.expense,
      icon: 'school',
      color: 0xFF1E6B4E,
    ),
    (
      name: 'Rumah',
      type: TransactionType.expense,
      icon: 'home',
      color: 0xFF2A8462,
    ),
    (
      name: 'Lainnya',
      type: TransactionType.expense,
      icon: 'more_horiz',
      color: 0xFF5C6A62,
    ),
    // Income
    (
      name: 'Gaji',
      type: TransactionType.income,
      icon: 'payments',
      color: 0xFF1E6B4E,
    ),
    (
      name: 'Bonus',
      type: TransactionType.income,
      icon: 'card_giftcard',
      color: 0xFF2A8462,
    ),
    (
      name: 'Investasi',
      type: TransactionType.income,
      icon: 'trending_up',
      color: 0xFF17513C,
    ),
    (
      name: 'Hadiah',
      type: TransactionType.income,
      icon: 'redeem',
      color: 0xFF2A8462,
    ),
    (
      name: 'Lainnya',
      type: TransactionType.income,
      icon: 'more_horiz',
      color: 0xFF5C6A62,
    ),
    // Wallet balance adjustment, both ways.
    (
      name: categoryUpdateBalance,
      type: TransactionType.expense,
      icon: 'sync',
      color: 0xFF3F6B7D,
    ),
    (
      name: categoryUpdateBalance,
      type: TransactionType.income,
      icon: 'sync',
      color: 0xFF3F6B7D,
    ),
  ];

  await db.batch((batch) {
    batch.insertAll(db.categories, [
      for (var i = 0; i < data.length; i++)
        CategoriesCompanion.insert(
          id: uuid.v4(),
          name: data[i].name,
          type: data[i].type,
          icon: data[i].icon,
          color: data[i].color,
          sortOrder: Value(i),
          defaultValue: const Value(true),
          createdAt: now,
          updatedAt: now,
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

  for (final type in [TransactionType.expense, TransactionType.income]) {
    final alreadyAvailable = available.any(
      (k) => k.type == type && k.name == categoryUpdateBalance,
    );
    if (alreadyAvailable) continue;

    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: uuid.v4(),
            name: categoryUpdateBalance,
            type: type,
            icon: 'sync',
            color: 0xFF3F6B7D,
            sortOrder: Value(available.where((k) => k.type == type).length),
            defaultValue: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }
}
