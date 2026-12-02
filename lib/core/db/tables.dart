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

  /// Selisih setel saldo dompet. Baris ini tetap ada sebagai jejak, tetapi
  /// bukan arus kas: laporan, ringkasan harian, dan konteks Asisten
  /// mengabaikannya lewat `sumber` ini.
  static const penyesuaian = 'penyesuaian';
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

  /// Sumber dana dompet. Kosong bila pengeluaran dibayar dari tabungan.
  ///
  /// Saldo dompet dihitung dari kolom ini, jadi pengeluaran dari tabungan
  /// **tidak** memotong dompet mana pun — uangnya sudah keluar dari dompet
  /// saat disetorkan ke target, dan memotongnya lagi berarti menghitung satu
  /// rupiah dua kali.
  TextColumn get walletId => text().nullable().references(Wallets, #id)();

  /// Sumber dana tabungan, dipakai bila pengeluaran dibayar dari target
  /// tabungan (mis. uang Liburan dipakai membeli tiket).
  TextColumn get goalId => text().nullable().references(SavingGoals, #id)();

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

  /// Penjaga terakhir di tingkat database.
  ///
  /// Selama ini hanya UI yang mencegah nominal nol/negatif dan jenis yang
  /// tidak dikenal. Satu jalur baru yang lupa memeriksa — pemulihan cadangan,
  /// impor, atau kode masa depan — akan menulis angka uang yang mustahil tanpa
  /// ada yang menahannya. `CHECK` menolak baris itu **apa pun** jalur
  /// masuknya, dan penolakannya menggagalkan seluruh transaksi database, jadi
  /// tidak ada data setengah jadi.
  ///
  /// Aturan sumber dana: **tepat satu** dari dompet atau tabungan. Nol sumber
  /// berarti uang muncul dari ketiadaan; dua sumber berarti satu pengeluaran
  /// memotong dua tempat sekaligus. Pemasukan wajib dari dompet — menambah uang
  /// ke tabungan adalah setoran, dan jalurnya sudah ada di halaman target.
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

  /// Transfer ke dompet yang sama tidak mengubah saldo mana pun, tetapi
  /// meninggalkan dua baris riwayat yang membingungkan. Ditolek di database
  /// supaya jalur mana pun — termasuk pemulihan cadangan — tidak bisa
  /// memasukkannya.
  @override
  List<String> get customConstraints => const [
    'CHECK (nominal > 0)',
    'CHECK (dari_wallet_id <> ke_wallet_id)',
  ];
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
