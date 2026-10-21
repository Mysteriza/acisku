import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'app_database.g.dart';

// 1. ACCOUNTS TABLE
@DataClassName('AccountEntry')
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  TextColumn get type => text()(); // bank, ewallet, cash, savings
  IntColumn get balance => integer().withDefault(const Constant(0))(); // Integer Rupiah
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  TextColumn get iconName => text().withDefault(const Constant('wallet'))();
  TextColumn get color => text().withDefault(const Constant('#10B981'))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 2. CATEGORIES TABLE
@DataClassName('CategoryEntry')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // 'expense' or 'income'
  TextColumn get icon => text()();
  TextColumn get color => text()();

  @override
  Set<Column> get primaryKey => {id};
}

// 3. TRANSACTIONS TABLE (LEDGER MUTATION)
@DataClassName('TransactionEntry')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  IntColumn get amount => integer()(); // Integer Rupiah (No float rounding)
  TextColumn get type => text()(); // 'expense', 'income', 'transfer'
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get categoryName => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get accountName => text()();
  TextColumn get targetAccountId => text().nullable().references(Accounts, #id)();
  TextColumn get targetAccountName => text().nullable()();
  IntColumn get transferFee => integer().withDefault(const Constant(0))();
  TextColumn get date => text()(); // YYYY-MM-DD
  TextColumn get time => text()(); // HH:mm
  IntColumn get timestamp => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get source => text().withDefault(const Constant('manual'))(); // 'manual', 'voice', 'scan'

  @override
  Set<Column> get primaryKey => {id};
}

// 4. BUDGETS TABLE
@DataClassName('BudgetEntry')
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get categoryName => text()();
  IntColumn get limitAmount => integer()();
  TextColumn get period => text().withDefault(const Constant('monthly'))();
  TextColumn get month => text()(); // YYYY-MM
  RealColumn get alertThreshold => real().withDefault(const Constant(0.80))();

  @override
  Set<Column> get primaryKey => {id};
}

// 5. SAVINGS GOALS TABLE
@DataClassName('SavingsGoalEntry')
class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmount => integer()();
  IntColumn get currentAmount => integer().withDefault(const Constant(0))();
  TextColumn get targetDate => text().nullable()();
  TextColumn get icon => text().withDefault(const Constant('laptop'))();
  TextColumn get color => text().withDefault(const Constant('#10B981'))();
  TextColumn get linkedAccountId => text().nullable().references(Accounts, #id)();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Accounts, Categories, Transactions, Budgets, SavingsGoals])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // Versioned migrations
    },
  );

  // --- ATOMIC LEDGER MUTATION ---
  Future<void> recordTransactionWithLedger(TransactionsCompanion tx) {
    return transaction(() async {
      await into(transactions).insert(tx);

      final amount = tx.amount.value;
      final type = tx.type.value;

      if (type == 'expense') {
        await customUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          variables: [Variable.withInt(amount), Variable.withString(tx.accountId.value)],
          updates: {accounts},
        );
      } else if (type == 'income') {
        await customUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          variables: [Variable.withInt(amount), Variable.withString(tx.accountId.value)],
          updates: {accounts},
        );
      } else if (type == 'transfer') {
        final fee = tx.transferFee.value;
        await customUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          variables: [Variable.withInt(amount + fee), Variable.withString(tx.accountId.value)],
          updates: {accounts},
        );
        if (tx.targetAccountId.value != null) {
          await customUpdate(
            'UPDATE accounts SET balance = balance + ? WHERE id = ?',
            variables: [Variable.withInt(amount), Variable.withString(tx.targetAccountId.value!)],
            updates: {accounts},
          );
        }
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'acisku_db.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
