import 'package:drift/drift.dart';

/// Enum values are stored as text so they can be read immediately
/// debug the database, and so that migration does not depend on ordinal order.
abstract final class WalletType {
  static const cash = 'tunai';
  static const bank = 'bank';
  static const ewallet = 'ewallet';
  static const other = 'lainnya';

  static const all = {cash, bank, ewallet, other};
}

abstract final class TransactionType {
  static const income = 'pemasukan';
  static const expense = 'pengeluaran';
}

abstract final class TransactionSource {
  static const manual = 'manual';
  static const sound = 'suara';

  /// Difference set wallet balance. This line remains as a trace, however
  /// not cash flow: reports, daily summaries and Assistant context
  /// ignore it via this `sumber`.
  static const adjustment = 'penyesuaian';
}

@DataClassName('Wallet')
class Wallets extends Table {
  TextColumn get id => text()();
  TextColumn get nama => text().withLength(min: 1, max: 40)();
  TextColumn get tipe => text().withDefault(const Constant(WalletType.cash))();
  IntColumn get saldoAwal => integer().withDefault(const Constant(0))();
  TextColumn get ikon => text().withDefault(const Constant('wallet'))();
  IntColumn get warna => integer().withDefault(const Constant(0xFF1E6B4E))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  BoolColumn get diarsipkan => boolean().withDefault(const Constant(false))();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('Category')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get nama => text().withLength(min: 1, max: 40)();
  TextColumn get tipe => text()();
  TextColumn get ikon => text()();
  IntColumn get warna => integer()();
  IntColumn get urutan => integer().withDefault(const Constant(0))();
  BoolColumn get bawaan => boolean().withDefault(const Constant(false))();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('Transaction')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get tipe => text()();
  IntColumn get nominal => integer()();

  /// Source of wallet funds. Empty if expenses are paid from savings.
  ///
  /// The wallet balance is calculated from this column, so expenses are from savings
  /// **don't** cut any wallets — the money is already out of the wallet
  /// when deposited into the target, and cutting it again means counting one
  /// rupiah twice.
  TextColumn get walletId => text().nullable().references(Wallets, #id)();

  /// Source of savings funds, used if expenses are paid from the target
  /// savings (e.g. holiday money used to buy tickets).
  TextColumn get goalId => text().nullable().references(SavingGoals, #id)();

  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get catatan => text().withLength(min: 0, max: 200).nullable()();
  IntColumn get terjadiPada => integer()();
  TextColumn get sumber =>
      text().withDefault(const Constant(TransactionSource.manual))();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  /// The final guard at the database level.
  ///
  /// So far, only the UI prevents zero/negative nominals and types
  /// unknown. One new path that forgot to check — backup restore,
  /// import, or future code — will write money figures that are impossible without
  /// someone is holding him back. `CHECK` rejects that line **any** path
  /// its entry, and rejection fails the entire database transaction, so
  /// no half-finished data.
  ///
  /// Fund source rules: **exactly one** from wallet or savings. Zero source
  /// means money arises from nothing; two sources means one expenditure
  /// cut two places at once. Mandatory entry from the wallet — adding money
  /// to savings is a deposit, and the path is already on the target page.
  @override
  List<String> get customConstraints => const [
    'CHECK (nominal > 0)',
    "CHECK (tipe IN ('pemasukan', 'pengeluaran'))",
    'CHECK ((wallet_id IS NOT NULL AND goal_id IS NULL) OR '
        '(wallet_id IS NULL AND goal_id IS NOT NULL))',
    "CHECK (tipe <> 'pemasukan' OR wallet_id IS NOT NULL)",
  ];
}

@DataClassName('Transfer')
class Transfers extends Table {
  TextColumn get id => text()();

  /// Reference names are differentiated so that drift does not result in two relations
  /// the same name to the table `wallets`.
  @ReferenceName('transferKeluar')
  TextColumn get dariWalletId => text().references(Wallets, #id)();

  @ReferenceName('transferMasuk')
  TextColumn get keWalletId => text().references(Wallets, #id)();
  IntColumn get nominal => integer()();
  TextColumn get catatan => text().withLength(min: 0, max: 200).nullable()();
  IntColumn get terjadiPada => integer()();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  /// Transfers to the same wallet do not change any balances, however
  /// leaving behind two confusing lines of history. Found in database
  /// so that any path — including backup recovery — is not possible
  /// enter it.
  @override
  List<String> get customConstraints => const [
    'CHECK (nominal > 0)',
    'CHECK (dari_wallet_id <> ke_wallet_id)',
  ];
}

@DataClassName('SavingsGoal')
class SavingGoals extends Table {
  TextColumn get id => text()();
  TextColumn get nama => text().withLength(min: 1, max: 60)();
  IntColumn get targetNominal => integer()();
  IntColumn get tenggat => integer().nullable()();
  TextColumn get ikon => text().withDefault(const Constant('savings'))();
  IntColumn get warna => integer().withDefault(const Constant(0xFF1E6B4E))();
  IntColumn get tercapaiPada => integer().nullable()();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SavingsContribution')
class SavingContributions extends Table {
  TextColumn get id => text()();
  TextColumn get goalId => text().references(SavingGoals, #id)();

  /// Empty means funds were added without deducting any wallet balance,
  /// for example, recording the money that has been collected before the target is set.
  TextColumn get walletId => text().nullable().references(Wallets, #id)();
  IntColumn get nominal => integer()();
  TextColumn get catatan => text().withLength(min: 0, max: 200).nullable()();
  IntColumn get terjadiPada => integer()();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Non-secret preferences. Secrets never enter this table.
@DataClassName('MetaRow')
class AppMeta extends Table {
  TextColumn get kunci => text()();
  TextColumn get nilai => text()();

  @override
  Set<Column<Object>> get primaryKey => {kunci};
}
