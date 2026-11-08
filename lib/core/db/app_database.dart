import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../errors/failure.dart';
import 'seed.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Saldo satu dompet. Transfer dan kontribusi tabungan ikut diperhitungkan.
typedef SaldoDompet = ({String walletId, String nama, int saldo});

@DriftDatabase(
  tables: [
    Wallets,
    Categories,
    Transactions,
    Transfers,
    SavingGoals,
    SavingContributions,
    AppMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Database di memori tanpa enkripsi, hanya untuk pengujian unit.
  AppDatabase.memori() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _buatIndex();
      await seedKategoriBawaan(this);
    },
    onUpgrade: (m, dari, ke) async {
      if (dari < 2) {
        // Versi 2: `saving_contributions.wallet_id` boleh kosong supaya dana
        // bisa ditambahkan tanpa memotong saldo dompet. Drift membuat ulang
        // tabel lalu menyalin seluruh baris lama apa adanya.
        await m.alterTable(TableMigration(savingContributions));
      }
      if (dari < 3) {
        // Versi 3: kategori "Update Saldo" untuk penyesuaian saldo dompet.
        // Instalasi lama sudah terisi kategori bawaan versi sebelumnya, jadi
        // tanpa langkah ini kategori itu tidak akan pernah muncul.
        await tambahKategoriUpdateSaldo(this);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _buatIndex() async {
    const index = [
      'CREATE INDEX IF NOT EXISTS idx_tx_tanggal ON transactions (terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_tx_wallet ON transactions (wallet_id, terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_tx_kategori ON transactions (category_id)',
      'CREATE INDEX IF NOT EXISTS idx_tx_tipe_tanggal ON transactions (tipe, terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_transfer_tanggal ON transfers (terjadi_pada)',
      'CREATE INDEX IF NOT EXISTS idx_kontribusi_goal ON saving_contributions (goal_id)',
    ];
    for (final sql in index) {
      await customStatement(sql);
    }
  }

  /// Saldo tiap dompet yang belum dihapus dan belum diarsipkan.
  static const String _sqlSaldoDompet = '''
SELECT
  w.id AS wallet_id,
  w.nama AS nama,
  w.saldo_awal
  + COALESCE((SELECT SUM(t.nominal) FROM transactions t
      WHERE t.wallet_id = w.id AND t.tipe = 'pemasukan' AND t.dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(t.nominal) FROM transactions t
      WHERE t.wallet_id = w.id AND t.tipe = 'pengeluaran' AND t.dihapus_pada IS NULL), 0)
  + COALESCE((SELECT SUM(tr.nominal) FROM transfers tr
      WHERE tr.ke_wallet_id = w.id AND tr.dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(tr.nominal) FROM transfers tr
      WHERE tr.dari_wallet_id = w.id AND tr.dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(sc.nominal) FROM saving_contributions sc
      WHERE sc.wallet_id = w.id AND sc.dihapus_pada IS NULL), 0)
  AS saldo
FROM wallets w
WHERE w.dihapus_pada IS NULL AND w.diarsipkan = 0
''';

  Stream<List<SaldoDompet>> watchSaldoSemua() {
    return customSelect(
      _sqlSaldoDompet,
      readsFrom: {wallets, transactions, transfers, savingContributions},
    ).watch().map(
      (baris) => baris
          .map(
            (r) => (
              walletId: r.read<String>('wallet_id'),
              nama: r.read<String>('nama'),
              saldo: r.read<int>('saldo'),
            ),
          )
          .toList(),
    );
  }

  Future<int> saldoWallet(String walletId) async {
    final hasil = await customSelect(
      'SELECT COALESCE(saldo, 0) AS saldo FROM ($_sqlSaldoDompet) WHERE wallet_id = ?',
      variables: [Variable<String>(walletId)],
      readsFrom: {wallets, transactions, transfers, savingContributions},
    ).getSingleOrNull();
    return hasil?.read<int>('saldo') ?? 0;
  }

  Future<String?> bacaMeta(String kunci) async {
    final baris = await (select(
      appMeta,
    )..where((t) => t.kunci.equals(kunci))).getSingleOrNull();
    return baris?.nilai;
  }

  Future<void> tulisMeta(String kunci, String nilai) {
    return into(appMeta).insertOnConflictUpdate(
      AppMetaCompanion.insert(kunci: kunci, nilai: nilai),
    );
  }

  /// Pemasukan dan pengeluaran pada satu hari lokal, reaktif terhadap
  /// perubahan tabel transaksi.
  Stream<({int masuk, int keluar})> watchRingkasanHari(DateTime hari) {
    final awal = DateTime(
      hari.year,
      hari.month,
      hari.day,
    ).millisecondsSinceEpoch;
    final akhir = DateTime(
      hari.year,
      hari.month,
      hari.day,
      23,
      59,
      59,
      999,
    ).millisecondsSinceEpoch;

    return customSelect(
      '''
SELECT
  COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS masuk,
  COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS keluar
FROM transactions
WHERE dihapus_pada IS NULL AND terjadi_pada BETWEEN ? AND ?
''',
      variables: [Variable<int>(awal), Variable<int>(akhir)],
      readsFrom: {transactions},
    ).watchSingle().map(
      (r) => (masuk: r.read<int>('masuk'), keluar: r.read<int>('keluar')),
    );
  }

  /// Penanda bahwa angka laporan perlu dihitung ulang.
  ///
  /// Laporan dihitung lewat beberapa kueri agregat sekali jalan, jadi angkanya
  /// tidak ikut berubah saat ada transaksi baru. Stream ini hanya memberi tahu
  /// bahwa tabel sumber laporan berubah; nilainya sengaja naik terus supaya
  /// pemakai tetap dihitung ulang meskipun hasil agregatnya kebetulan sama
  /// (mis. nominal diubah pada hari yang sama).
  Stream<int> watchRevisiLaporan() {
    var revisi = 0;
    return customSelect(
      'SELECT 1 AS x',
      readsFrom: {transactions, categories},
    ).watch().map((_) => revisi++);
  }
}

/// Membuka database terenkripsi SQLCipher.
///
/// [pragmaKey] harus berbentuk `x'<hex 32 byte>'` dari `KeyManager`.
///
/// Kunci yang salah tidak ditolak oleh `PRAGMA key`; SQLCipher baru gagal saat
/// halaman pertama dibaca. Karena itu skema langsung diprobe di sini supaya
/// kegagalan muncul sebagai [DatabaseException] yang jelas, bukan
/// "file is not a database" jauh di dalam query fitur.
Future<AppDatabase> bukaDatabaseTerenkripsi({required String pragmaKey}) async {
  final dir = await getApplicationSupportDirectory();
  final berkas = File(p.join(dir.path, 'acisku.db'));
  final sudahAda = berkas.existsSync();

  final db = AppDatabase(
    NativeDatabase.createInBackground(
      berkas,
      setup: (db) {
        db.execute('PRAGMA key = $pragmaKey;');
        db.execute('PRAGMA cipher_memory_security = ON;');
        db.select('SELECT count(*) FROM sqlite_master;');
      },
    ),
  );

  try {
    await db.customSelect('SELECT count(*) FROM sqlite_master;').get();
  } on SqliteException {
    await db.close();
    // Berkas lama dengan kunci baru berarti kunci di Keystore hilang. Data
    // tidak dihapus: pengguna masih bisa memulihkan dari cadangan.
    if (sudahAda) throw const DatabaseException();
    rethrow;
  }

  return db;
}

/// Nama berkas database beserta jurnal yang menyertainya.
const List<String> _berkasDatabase = [
  'acisku.db',
  'acisku.db-wal',
  'acisku.db-shm',
];

/// Menghapus database lokal dari penyimpanan.
///
/// Wajib dipakai saat kunci database ikut dihapus: berkas yang tertinggal tidak
/// akan pernah bisa dibuka lagi — kunci barunya berbeda — dan aplikasi hanya
/// akan gagal membuka database setiap kali dijalankan.
Future<void> hapusBerkasDatabase() async {
  final dir = await getApplicationSupportDirectory();
  for (final nama in _berkasDatabase) {
    final berkas = File(p.join(dir.path, nama));
    if (!berkas.existsSync()) continue;
    try {
      await berkas.delete();
    } on FileSystemException {
      // Berkas terkunci proses lain: biarkan, pemanggil tetap melanjutkan
      // karena kuncinya sudah tidak ada dan isinya tidak terbaca lagi.
    }
  }
}
