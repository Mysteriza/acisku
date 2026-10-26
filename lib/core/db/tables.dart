import 'package:drift/drift.dart';

/// Nilai enum disimpan sebagai teks supaya bisa dibaca langsung saat
/// men-debug database, dan supaya migrasi tidak bergantung urutan ordinal.
abstract final class TipeDompet {
  static const tunai = 'tunai';
  static const bank = 'bank';
  static const ewallet = 'ewallet';
  static const lainnya = 'lainnya';

  static const semua = {tunai, bank, ewallet, lainnya};
}

abstract final class TipeTransaksi {
  static const pemasukan = 'pemasukan';
  static const pengeluaran = 'pengeluaran';
}

abstract final class SumberTransaksi {
  static const manual = 'manual';
  static const suara = 'suara';
}

@DataClassName('Dompet')
class Wallets extends Table {
  TextColumn get id => text()();
  TextColumn get nama => text().withLength(min: 1, max: 40)();
  TextColumn get tipe => text().withDefault(const Constant(TipeDompet.tunai))();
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

@DataClassName('Kategori')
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

@DataClassName('Transaksi')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get tipe => text()();
  IntColumn get nominal => integer()();
  TextColumn get walletId => text().references(Wallets, #id)();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get catatan => text().withLength(min: 0, max: 200).nullable()();
  IntColumn get terjadiPada => integer()();
  TextColumn get sumber =>
      text().withDefault(const Constant(SumberTransaksi.manual))();
  IntColumn get dibuatPada => integer()();
  IntColumn get diubahPada => integer()();
  IntColumn get dihapusPada => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('Transfer')
class Transfers extends Table {
  TextColumn get id => text()();

  /// Nama referensi dibedakan supaya drift tidak menghasilkan dua relasi
  /// bernama sama ke tabel `wallets`.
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
}

@DataClassName('TargetTabungan')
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

@DataClassName('KontribusiTabungan')
class SavingContributions extends Table {
  TextColumn get id => text()();
  TextColumn get goalId => text().references(SavingGoals, #id)();

  /// Kosong berarti dana ditambahkan tanpa memotong saldo dompet mana pun,
  /// misal mencatat uang yang sudah terkumpul sebelum target dibuat.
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

/// Preferensi non-rahasia. Rahasia tidak pernah masuk tabel ini.
@DataClassName('MetaBaris')
class AppMeta extends Table {
  TextColumn get kunci => text()();
  TextColumn get nilai => text()();

  @override
  Set<Column<Object>> get primaryKey => {kunci};
}
