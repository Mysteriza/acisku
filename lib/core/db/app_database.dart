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
  int get schemaVersion => 6;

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
      if (dari < 5) {
        // Versi 4 + 5 dibangun ulang bersama, karena keduanya menyentuh tabel
        // yang sama: v4 memasang `CHECK` nominal/jenis, v5 mengizinkan sumber
        // dana berupa tabungan (`goal_id`) sekaligus mewajibkan tepat satu
        // sumber. Dua langkah `alterTable` berurutan akan menyalin kolom
        // `goal_id` yang belum ada di tabel lama dan menggagalkan migrasi.
        //
        // `newColumns` memberi tahu drift bahwa `goal_id` belum ada, jadi
        // kolom itu tidak ikut di-SELECT dari tabel lama.
        //
        // Penyalinan tabel akan gagal total bila satu baris lama melanggar
        // `CHECK` — aplikasi tidak bisa dibuka sama sekali. Baris seperti itu
        // (nominal nol/negatif, jenis asing, transfer ke dompet sendiri) tidak
        // mungkin dibuat UI versi mana pun; kalau ada, ia **dipindahkan ke tabel
        // arsip** lebih dulu: tidak dihapus, dan nominalnya tidak "diperbaiki",
        // karena mengarang angka uang lebih buruk daripada menyimpannya apa
        // adanya di tempat yang tidak ikut dihitung.
        await _arsipkanBarisTidakSah();
        final punyaTransaksi = await _punyaTabel('transactions');
        final punyaTransfer = await _punyaTabel('transfers');
        if (punyaTransaksi) {
          await m.alterTable(
            TableMigration(transactions, newColumns: [transactions.goalId]),
          );
        }
        if (punyaTransfer) {
          await m.alterTable(TableMigration(transfers));
        }
        // Tabel dibuat ulang; indeksnya dipastikan ada lagi.
        if (punyaTransaksi && punyaTransfer) await _buatIndex();
      }
      if (dari < 6) {
        // Versi 6: penyesuaian saldo dompet ditandai sebagai sumber
        // `penyesuaian`. Baris lama dikenali dari kategorinya, supaya laporan
        // yang sudah terlanjur memuatnya ikut bersih tanpa menghapus data.
        //
        // Database lama bisa belum punya tabel/kolom ini (fixture migrasi v1
        // hanya membangun sebagian skema), jadi keberadaannya diperiksa dulu.
        final punyaKategori = await _punyaTabel('categories');
        final punyaTransaksi = await _punyaTabel('transactions');
        if (punyaKategori && punyaTransaksi) {
          final kolom = await customSelect('PRAGMA table_info(transactions)')
              .get();
          final punyaSumber = kolom.any(
            (b) => b.read<String>('name') == 'sumber',
          );
          if (punyaSumber) {
            await customStatement('''
UPDATE transactions SET sumber = 'penyesuaian'
WHERE category_id IN (
  SELECT id FROM categories WHERE nama = 'Update Saldo'
)
''');
          }
        }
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

  /// Apakah tabel ini ada di berkas yang sedang dimigrasi.
  ///
  /// Dipakai migrasi v4: berkas lama yang tidak lengkap (mis. dibuat versi awal
  /// lalu terputus) tidak boleh membuat aplikasi gagal dibuka hanya karena
  /// `UPDATE` menyasar tabel yang tidak ada.
  Future<bool> _punyaTabel(String nama) async {
    final hasil = await customSelect(
      "SELECT 1 AS ada FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable<String>(nama)],
    ).getSingleOrNull();
    return hasil != null;
  }

  /// Memindahkan baris yang mustahil ke tabel arsip sebelum tabel dibangun
  /// ulang untuk versi 4.
  ///
  /// Tabel arsip sengaja tidak ikut skema drift: hanya muncul di perangkat yang
  /// benar-benar punya baris rusak, tidak pernah dibaca aplikasi, dan tidak
  /// ikut cadangan. Isinya cukup untuk memeriksa apa yang dibuang (id, alasan,
  /// dan nilai pentingnya sebagai teks).
  Future<void> _arsipkanBarisTidakSah() async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    const arsip =
        'CREATE TABLE IF NOT EXISTS %s_tidak_sah (\n'
        '  id TEXT NOT NULL PRIMARY KEY,\n'
        '  alasan TEXT NOT NULL,\n'
        '  muatan TEXT NOT NULL,\n'
        '  dipindahkan_pada INTEGER NOT NULL\n'
        ')';

    if (await _punyaTabel('transactions')) {
      await customStatement(arsip.replaceFirst('%s', 'transactions'));
      await customStatement('''
INSERT OR REPLACE INTO transactions_tidak_sah
  (id, alasan, muatan, dipindahkan_pada)
SELECT id,
       CASE WHEN nominal <= 0 THEN 'nominal tidak sah'
            ELSE 'jenis tidak dikenal' END,
       'tipe=' || tipe || ';nominal=' || CAST(nominal AS TEXT) ||
       ';wallet=' || wallet_id || ';kategori=' || category_id ||
       ';waktu=' || CAST(terjadi_pada AS TEXT),
       $sekarang
FROM transactions
WHERE nominal <= 0 OR tipe NOT IN ('pemasukan', 'pengeluaran')
''');
      await customStatement(
        'DELETE FROM transactions WHERE nominal <= 0 OR tipe NOT IN '
        "('pemasukan', 'pengeluaran')",
      );
    }

    if (await _punyaTabel('transfers')) {
      await customStatement(arsip.replaceFirst('%s', 'transfers'));
      await customStatement('''
INSERT OR REPLACE INTO transfers_tidak_sah
  (id, alasan, muatan, dipindahkan_pada)
SELECT id,
       CASE WHEN nominal <= 0 THEN 'nominal tidak sah'
            ELSE 'dompet asal sama dengan tujuan' END,
       'dari=' || dari_wallet_id || ';ke=' || ke_wallet_id ||
       ';nominal=' || CAST(nominal AS TEXT) ||
       ';waktu=' || CAST(terjadi_pada AS TEXT),
       $sekarang
FROM transfers
WHERE nominal <= 0 OR dari_wallet_id = ke_wallet_id
''');
      await customStatement(
        'DELETE FROM transfers WHERE nominal <= 0 OR '
        'dari_wallet_id = ke_wallet_id',
      );
    }
  }

  /// Saldo tiap dompet yang belum dihapus dan belum diarsipkan.
  ///
  /// Tiap sumber diagregasi sekali per dompet lewat `GROUP BY` di subkueri,
  /// lalu digabung dengan `LEFT JOIN`. Versi sebelumnya memakai lima subkueri
  /// berkorelasi, sehingga setiap dompet memicu lima pemindaian penuh: biayanya
  /// tumbuh sebanding jumlah dompet kali jumlah transaksi, dan kueri ini
  /// dijalankan ulang setiap kali stream saldo berubah.
  static const String _sqlSaldoDompet = '''
SELECT
  w.id AS wallet_id,
  w.nama AS nama,
  w.saldo_awal
  + COALESCE(tx.total, 0)
  + COALESCE(tm.total, 0)
  - COALESCE(tk.total, 0)
  - COALESCE(sc.total, 0)
  AS saldo
FROM wallets w
LEFT JOIN (
  SELECT wallet_id,
         SUM(CASE tipe
               WHEN 'pemasukan' THEN nominal
               WHEN 'pengeluaran' THEN -nominal
               ELSE 0
             END) AS total
  FROM transactions
  WHERE dihapus_pada IS NULL
  GROUP BY wallet_id
) tx ON tx.wallet_id = w.id
LEFT JOIN (
  SELECT ke_wallet_id AS wallet_id, SUM(nominal) AS total
  FROM transfers
  WHERE dihapus_pada IS NULL
  GROUP BY ke_wallet_id
) tm ON tm.wallet_id = w.id
LEFT JOIN (
  SELECT dari_wallet_id AS wallet_id, SUM(nominal) AS total
  FROM transfers
  WHERE dihapus_pada IS NULL
  GROUP BY dari_wallet_id
) tk ON tk.wallet_id = w.id
LEFT JOIN (
  SELECT wallet_id, SUM(nominal) AS total
  FROM saving_contributions
  WHERE dihapus_pada IS NULL AND wallet_id IS NOT NULL
  GROUP BY wallet_id
) sc ON sc.wallet_id = w.id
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
WHERE dihapus_pada IS NULL
  AND sumber != 'penyesuaian'
  AND terjadi_pada BETWEEN ? AND ?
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

  /// Mengosongkan seluruh tabel data dalam **satu** transaksi.
  ///
  /// Urutannya mengikuti kunci asing: anak dulu, induk belakangan. Dipakai
  /// "Reset seluruh catatan" (PIN tetap). Sebelumnya layar Pengaturan menjalankan
  /// tujuh `delete` terpisah, sehingga proses yang mati di antara langkahnya
  /// meninggalkan setoran terhapus sementara transaksinya masih ada — saldo
  /// dompet jadi salah permanen tanpa jalan pulih selain memulihkan cadangan.
  Future<void> hapusSeluruhData() {
    return transaction(() async {
      await delete(savingContributions).go();
      await delete(transactions).go();
      await delete(transfers).go();
      await delete(savingGoals).go();
      await delete(categories).go();
      await delete(wallets).go();
      await delete(appMeta).go();
    });
  }
}

/// PRAGMA yang dipasang pada setiap koneksi baru, dalam urutan ini.
///
/// Dipisah dari pembukaan database supaya susunannya bisa diuji dengan database
/// biasa: `PRAGMA key` diabaikan SQLite tanpa SQLCipher, sedangkan pengaruh
/// `journal_mode` dan `synchronous` bisa diperiksa sungguhan.
///
/// WAL memisahkan pembaca dari penulis: stream yang menonton tabel tidak lagi
/// menunggu commit selesai, dan satu commit tidak perlu dua fsync. `NORMAL`
/// aman bersama WAL — transaksi tetap atomik; yang dikorbankan hanya ketahanan
/// terhadap mati listrik tepat setelah commit, bukan terhadap kerusakan
/// database. `cipher_memory_security` mencegah kunci dan halaman sisa tertinggal
/// di memori setelah dipakai.
List<String> pragmaAwal(String pragmaKey) => [
  'PRAGMA key = $pragmaKey;',
  'PRAGMA cipher_memory_security = ON;',
  'PRAGMA journal_mode = WAL;',
  'PRAGMA synchronous = NORMAL;',
];

/// Membuka database terenkripsi SQLCipher.
/// [pragmaKey] harus berbentuk `x'<hex 32 byte>'` dari `KeyManager`.
///
/// Kunci yang salah tidak ditolak oleh `PRAGMA key`; SQLCipher baru gagal saat
/// halaman pertama dibaca. Karena itu skema langsung diprobe di sini supaya
/// kegagalan muncul sebagai [DatabaseException] yang jelas, bukan
/// "file is not a database" jauh di dalam query fitur.
Future<AppDatabase> bukaDatabaseTerenkripsi({required String pragmaKey}) async {
  final dir = await getApplicationSupportDirectory();
  final berkas = File(p.join(dir.path, 'acisku.db'));
  final penanda = File(p.join(dir.path, _namaPenandaSesi));
  final sudahAda = berkas.existsSync();
  // Penanda yang masih tertinggal berarti sesi sebelumnya tidak ditutup
  // dengan rapi: proses dibunuh, aplikasi crash, atau perangkat mati. Hanya
  // dalam keadaan itu pemeriksaan keutuhan dijalankan, karena pemeriksaan itu
  // membaca seluruh berkas dan tidak perlu dibayar setiap kali aplikasi dibuka.
  final perluDiperiksa = sudahAda && penanda.existsSync();

  final db = AppDatabase(
    NativeDatabase.createInBackground(
      berkas,
      setup: (db) {
        for (final sql in pragmaAwal(pragmaKey)) {
          db.execute(sql);
        }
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

  if (perluDiperiksa) {
    try {
      await pastikanDatabaseUtuh(db);
    } on DatabaseRusakFailure {
      await db.close();
      rethrow;
    }
  }

  // Penanda ditulis setelah pemeriksaan lolos, dan dihapus saat database
  // ditutup dengan rapi. Berkas ini murah: satu penulisan kecil per pembukaan.
  try {
    await penanda.writeAsString(DateTime.now().toIso8601String(), flush: true);
  } on FileSystemException {
    // Tanpa penanda, pemeriksaan keutuhan hanya terlewat — bukan kegagalan
    // yang layak menghalangi aplikasi dibuka.
  }

  return db;
}

/// Nama berkas penanda sesi yang sedang berjalan.
const String _namaPenandaSesi = 'sesi.berjalan';

/// Menutup database sekaligus menghapus penanda sesi.
///
/// Wajib dipakai sebagai ganti `db.close()` langsung: penanda yang tertinggal
/// membuat pembukaan berikutnya menjalankan pemeriksaan keutuhan.
Future<void> tutupDatabase(AppDatabase db) async {
  try {
    await db.close();
  } on Object {
    // Koneksi yang sudah ditutup (mis. reset data menutupnya lebih dulu) tidak
    // boleh melempar dari `onDispose`: galat di sana menggantungkan pembuangan
    // provider yang memicunya.
  }
  try {
    final dir = await getApplicationSupportDirectory();
    final penanda = File(p.join(dir.path, _namaPenandaSesi));
    if (penanda.existsSync()) await penanda.delete();
  } on Object {
    // Gagal menghapus penanda hanya berarti pemeriksaan keutuhan ikut jalan
    // pada pembukaan berikutnya. Tidak ada data yang terancam.
  }
}

/// Melempar [DatabaseRusakFailure] bila halaman database tidak konsisten.
///
/// Hanya dipanggil setelah sesi yang tidak ditutup rapi, jadi biayanya tidak
/// dibayar pada pembukaan normal. Tanpa pemeriksaan ini, berkas yang rusak
/// baru ketahuan jauh di dalam layar fitur — sebagai galat tanpa penjelasan dan
/// tanpa saran pemulihan.
Future<void> pastikanDatabaseUtuh(AppDatabase db) async {
  final List<String> hasil;
  try {
    final baris = await db.customSelect('PRAGMA integrity_check').get();
    hasil = [for (final b in baris) b.read<String>(b.data.keys.first)];
  } on Object {
    // Kueri pemeriksaan sendiri gagal: berkas tidak bisa dibaca sebagai
    // database SQLite yang sah.
    throw const DatabaseRusakFailure();
  }

  if (integritasUtuh(hasil)) return;
  throw const DatabaseRusakFailure();
}

/// `true` bila keluaran `PRAGMA integrity_check` menyatakan database sehat.
///
/// SQLite menjawab dengan satu baris `ok` untuk database yang sehat, dan satu
/// baris per masalah bila tidak. Dipisah dari [pastikanDatabaseUtuh] supaya
/// pembacaan hasilnya bisa diuji tanpa membuat database rusak.
bool integritasUtuh(List<String> hasil) =>
    hasil.length == 1 && hasil.single.trim() == 'ok';

/// Nama berkas database beserta jurnal dan penanda sesinya.
const List<String> _berkasDatabase = [
  'acisku.db',
  'acisku.db-wal',
  'acisku.db-shm',
  _namaPenandaSesi,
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
