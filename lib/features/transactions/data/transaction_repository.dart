import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/rupiah.dart';

/// Baris transaksi lengkap dengan kategori dan sumber dananya, supaya UI tidak
/// perlu query tambahan per baris.
///
/// Tepat satu dari [dompet] atau [tabungan] terisi: pengeluaran bisa dibayar
/// dari saldo dompet atau dari dana target tabungan.
typedef BarisTransaksi = ({
  Transaksi transaksi,
  Kategori kategori,
  Dompet? dompet,
  TargetTabungan? tabungan,
});

/// Satu catatan yang pernah dipakai, beserta kategori terakhir untuk catatan
/// itu. Dipakai sebagai isian cepat dan sebagai sumber belajar kategori.
///
/// [kategoriId] `null` berarti catatan itu milik pemindahan dana, yang memang
/// tidak berkategori.
class CatatanRiwayat {
  const CatatanRiwayat({required this.catatan, this.kategoriId});

  final String catatan;
  final String? kategoriId;
}

class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  /// Dasar semua kueri baris transaksi: kategori wajib ada, sedangkan sumber
  /// dana bisa dompet **atau** tabungan — karena itu kedua join-nya outer.
  /// Inner join akan menghilangkan seluruh pengeluaran dari tabungan.
  JoinedSelectStatement<HasResultSet, dynamic> _dasar() {
    return _db.select(_db.transactions).join([
      innerJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.transactions.categoryId),
      ),
      leftOuterJoin(
        _db.wallets,
        _db.wallets.id.equalsExp(_db.transactions.walletId),
      ),
      leftOuterJoin(
        _db.savingGoals,
        _db.savingGoals.id.equalsExp(_db.transactions.goalId),
      ),
    ]);
  }

  List<BarisTransaksi> _petakan(List<TypedResult> baris) {
    return baris
        .map(
          (r) => (
            transaksi: r.readTable(_db.transactions),
            kategori: r.readTable(_db.categories),
            dompet: r.readTableOrNull(_db.wallets),
            tabungan: r.readTableOrNull(_db.savingGoals),
          ),
        )
        .toList();
  }

  /// Transaksi pada satu hari lokal.
  Stream<List<BarisTransaksi>> watchHari(DateTime hari) {
    final awal = DateTime(hari.year, hari.month, hari.day);
    final akhir = DateTime(hari.year, hari.month, hari.day, 23, 59, 59, 999);

    final kueri = _dasar()
      ..where(
        _db.transactions.dihapusPada.isNull() &
            _db.transactions.terjadiPada.isBetweenValues(
              awal.millisecondsSinceEpoch,
              akhir.millisecondsSinceEpoch,
            ),
      )
      ..orderBy([OrderingTerm.desc(_db.transactions.terjadiPada)]);

    return kueri.watch().map(_petakan);
  }

  /// Pencarian dan filter untuk layar Riwayat.
  Stream<List<BarisTransaksi>> cari({
    String? kata,
    String? tipe,
    String? walletId,
    List<String> categoryIds = const [],
    int? minNominal,
    int? maxNominal,
    int limit = 50,
  }) {
    final kueri = _dasar()..where(_db.transactions.dihapusPada.isNull());

    if (tipe != null && tipe.isNotEmpty) {
      kueri.where(_db.transactions.tipe.equals(tipe));
    }
    if (walletId != null && walletId.isNotEmpty) {
      kueri.where(_db.transactions.walletId.equals(walletId));
    }
    if (categoryIds.isNotEmpty) {
      kueri.where(_db.transactions.categoryId.isIn(categoryIds));
    }
    if (minNominal != null) {
      kueri.where(_db.transactions.nominal.isBiggerOrEqualValue(minNominal));
    }
    if (maxNominal != null) {
      kueri.where(_db.transactions.nominal.isSmallerOrEqualValue(maxNominal));
    }
    if (kata != null && kata.trim().isNotEmpty) {
      final pola = '%${kata.trim()}%';
      kueri.where(
        _db.transactions.catatan.like(pola) |
            _db.categories.nama.like(pola) |
            _db.wallets.nama.like(pola),
      );
    }

    kueri
      ..orderBy([OrderingTerm.desc(_db.transactions.terjadiPada)])
      ..limit(limit);

    return kueri.watch().map(_petakan);
  }

  Future<Transaksi?> cariSatu(String id) => (_db.select(
    _db.transactions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Jenis untuk catatan pindah dana.
  ///
  /// Pemindahan tinggal di tabelnya sendiri, jadi nilai ini tidak pernah masuk
  /// kolom `tipe` tabel transaksi; ia hanya dipakai sebagai kunci riwayat
  /// catatan supaya Pengeluaran, Pemasukan, dan Transfer tidak bercampur.
  static const String tipeTransfer = 'transfer';

  bool _pindahDana(String tipe) => tipe == tipeTransfer;

  /// Berapa baris aktif yang memakai catatan ini, **hanya untuk jenis itu**.
  ///
  /// Catatan yang teksnya sama pada Pengeluaran dan Pemasukan adalah dua entri
  /// berbeda, jadi hitungannya pun dipisah.
  Future<int> jumlahCatatan(String catatan, {required String tipe}) async {
    if (_pindahDana(tipe)) {
      final kueri = _db.selectOnly(_db.transfers)
        ..addColumns([_db.transfers.id.count()])
        ..where(
          _db.transfers.catatan.equals(catatan) &
              _db.transfers.dihapusPada.isNull(),
        );
      final hasil = await kueri.getSingle();
      return hasil.read(_db.transfers.id.count()) ?? 0;
    }

    final kueri = _db.selectOnly(_db.transactions)
      ..addColumns([_db.transactions.id.count()])
      ..where(
        _db.transactions.catatan.equals(catatan) &
            _db.transactions.tipe.equals(tipe) &
            _db.transactions.dihapusPada.isNull(),
      );
    final hasil = await kueri.getSingle();
    return hasil.read(_db.transactions.id.count()) ?? 0;
  }

  /// Mengganti teks catatan pada baris jenis itu yang memakainya.
  ///
  /// Catatan bukan entitas tersendiri, jadi mengganti namanya hanya bisa
  /// dilakukan dengan mengganti teksnya. Nominal, dompet, kategori, dan tanggal
  /// tidak tersentuh, dan jenis lain tidak ikut berubah.
  Future<int> gantiCatatan({
    required String lama,
    required String baru,
    required String tipe,
  }) async {
    final rapi = baru.trim();
    final sekarang = DateTime.now().millisecondsSinceEpoch;

    if (_pindahDana(tipe)) {
      return (_db.update(
        _db.transfers,
      )..where((t) => t.catatan.equals(lama) & t.dihapusPada.isNull())).write(
        TransfersCompanion(
          catatan: Value(rapi.isEmpty ? null : rapi),
          diubahPada: Value(sekarang),
        ),
      );
    }

    return (_db.update(_db.transactions)..where(
          (t) =>
              t.catatan.equals(lama) &
              t.tipe.equals(tipe) &
              t.dihapusPada.isNull(),
        ))
        .write(
          TransactionsCompanion(
            catatan: Value(rapi.isEmpty ? null : rapi),
            diubahPada: Value(sekarang),
          ),
        );
  }

  /// Menghapus teks catatan dari baris jenis itu yang memakainya.
  ///
  /// Barisnya tetap ada; hanya catatannya yang dikosongkan.
  Future<int> hapusCatatan(String catatan, {required String tipe}) async {
    LogDebug.instance.info('[aksi] hapus catatan ($tipe).');
    final sekarang = DateTime.now().millisecondsSinceEpoch;

    if (_pindahDana(tipe)) {
      return (_db.update(_db.transfers)
            ..where((t) => t.catatan.equals(catatan) & t.dihapusPada.isNull()))
          .write(
            TransfersCompanion(
              catatan: const Value(null),
              diubahPada: Value(sekarang),
            ),
          );
    }

    return (_db.update(_db.transactions)..where(
          (t) =>
              t.catatan.equals(catatan) &
              t.tipe.equals(tipe) &
              t.dihapusPada.isNull(),
        ))
        .write(
          TransactionsCompanion(
            catatan: const Value(null),
            diubahPada: Value(sekarang),
          ),
        );
  }

  /// Catatan jenis [tipe] beserta kategori terakhirnya, terbaru dulu.
  ///
  /// Sumbernya tabel yang menyimpan transaksinya, jadi catatan ikut hilang saat
  /// barisnya dihapus dan tidak ada daftar terpisah yang bisa basi. Untuk
  /// [tipeTransfer] sumbernya tabel `transfers`, yang tidak punya kategori.
  ///
  /// `category_id` adalah kolom telanjang dengan satu agregat `MAX()`, dan
  /// SQLite menjamin kolom telanjang diambil dari baris yang menghasilkan nilai
  /// maksimum — yaitu kategori dari pemakaian terakhir, bukan sembarang baris.
  Stream<List<CatatanRiwayat>> watchCatatanRiwayat({
    required String tipe,
    int batas = 50,
    String? kategoriId,
  }) {
    if (_pindahDana(tipe)) {
      return _db
          .customSelect(
            '''
SELECT catatan, MAX(terjadi_pada) AS terakhir
FROM transfers
WHERE dihapus_pada IS NULL
  AND catatan IS NOT NULL
  AND TRIM(catatan) <> ''
GROUP BY catatan
ORDER BY terakhir DESC
LIMIT ?
''',
            variables: [Variable<int>(batas)],
            readsFrom: {_db.transfers},
          )
          .watch()
          .map(
            (baris) => [
              for (final b in baris)
                CatatanRiwayat(catatan: b.read<String>('catatan')),
            ],
          );
    }

    final saringKategori = kategoriId == null ? '' : 'AND category_id = ?';

    return _db
        .customSelect(
          '''
SELECT catatan, category_id, MAX(terjadi_pada) AS terakhir
FROM transactions
WHERE dihapus_pada IS NULL
  AND sumber != 'penyesuaian'
  AND tipe = ?
  AND catatan IS NOT NULL
  AND TRIM(catatan) <> ''
  $saringKategori
GROUP BY catatan
ORDER BY terakhir DESC
LIMIT ?
''',
          variables: [
            Variable<String>(tipe),
            if (kategoriId != null) Variable<String>(kategoriId),
            Variable<int>(batas),
          ],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map(
          (baris) => [
            for (final b in baris)
              CatatanRiwayat(
                catatan: b.read<String>('catatan'),
                kategoriId: b.read<String>('category_id'),
              ),
          ],
        );
  }

  /// Menyimpan transaksi baru atau memperbarui yang sudah ada.
  ///
  /// [walletId] dan [goalId] saling meniadakan: tepat satu harus diisi.
  /// Pengeluaran boleh dibayar dari tabungan, dengan syarat dananya cukup —
  /// diperiksa **di dalam** transaksi database supaya dua penyimpanan yang
  /// berjalan berdekatan tidak sama-sama lolos.
  ///
  /// [id] pada baris yang sedang diubah tidak dihitung sebagai pemakaian saat
  /// memeriksa sisa dana tabungan: mengubah nominal 30.000 menjadi 60.000 pada
  /// tabungan 100.000 harus boleh, karena 30.000 milik baris itu sendiri.
  Future<String> simpan({
    String? id,
    required String tipe,
    required int nominal,
    String? walletId,
    String? goalId,
    required String categoryId,
    String? catatan,
    required DateTime terjadiPada,
    String sumber = SumberTransaksi.manual,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan transaksi $tipe${id == null ? ' baru' : ' (ubah)'}.',
    );
    if (nominal <= 0) {
      throw ArgumentError.value(
        nominal,
        'nominal',
        'Nominal transaksi harus lebih besar dari nol.',
      );
    }
    if ((walletId == null) == (goalId == null)) {
      throw ArgumentError(
        'Transaksi harus punya tepat satu sumber dana: dompet atau tabungan.',
      );
    }
    if (goalId != null && tipe != TipeTransaksi.pengeluaran) {
      throw ArgumentError.value(
        tipe,
        'tipe',
        'Pemasukan hanya bisa masuk ke dompet. Menambah dana tabungan '
            'dilakukan dari halaman target.',
      );
    }

    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final waktu = terjadiPada.millisecondsSinceEpoch;

    return _db.transaction(() async {
      if (goalId != null) {
        final tersedia = await danaTabungan(goalId, kecualiTransaksi: id);
        if (nominal > tersedia) {
          throw DanaTidakCukupFailure(
            'Dana tabungan tidak cukup. Tersisa '
            '${formatRupiah(tersedia)}.',
          );
        }
      }

      if (id == null) {
        final baru = _uuid.v4();
        await _db
            .into(_db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: baru,
                tipe: tipe,
                nominal: nominal,
                walletId: Value(walletId),
                goalId: Value(goalId),
                categoryId: categoryId,
                catatan: Value(catatan),
                terjadiPada: waktu,
                sumber: Value(sumber),
                dibuatPada: sekarang,
                diubahPada: sekarang,
              ),
            );
        return baru;
      }

      await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          tipe: Value(tipe),
          nominal: Value(nominal),
          walletId: Value(walletId),
          goalId: Value(goalId),
          categoryId: Value(categoryId),
          catatan: Value(catatan),
          terjadiPada: Value(waktu),
          diubahPada: Value(sekarang),
        ),
      );
      return id;
    });
  }

  /// Dana tabungan yang masih bisa dipakai.
  ///
  /// Saldo target = jumlah setoran aktif − pengeluaran yang dibayar dari target
  /// itu. [kecualiTransaksi] dipakai saat mengubah baris: nominal baris itu
  /// dianggap belum terpakai sehingga perubahan naik tetap bisa disimpan.
  Future<int> danaTabungan(String goalId, {String? kecualiTransaksi}) async {
    final hasil = await _db
        .customSelect(
          '''
SELECT
  COALESCE((SELECT SUM(nominal) FROM saving_contributions
      WHERE goal_id = ? AND dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(nominal) FROM transactions
      WHERE goal_id = ? AND tipe = 'pengeluaran' AND dihapus_pada IS NULL
        AND (? IS NULL OR id <> ?)), 0)
  AS tersedia
''',
          variables: [
            Variable<String>(goalId),
            Variable<String>(goalId),
            Variable<String>(kecualiTransaksi),
            Variable<String>(kecualiTransaksi),
          ],
          readsFrom: {_db.savingContributions, _db.transactions},
        )
        .getSingle();
    return hasil.read<int>('tersedia');
  }

  Future<void> hapus(String id) async {
    LogDebug.instance.info('[aksi] hapus transaksi.');
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        dihapusPada: Value(sekarang),
        diubahPada: Value(sekarang),
      ),
    );
  }

  Future<String> simpanTransfer({
    String? id,
    required String dariWalletId,
    required String keWalletId,
    required int nominal,
    String? catatan,
    required DateTime terjadiPada,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan transfer${id == null ? ' baru' : ' (ubah)'}.',
    );
    // Transfer ke dompet yang sama tidak mengubah saldo apa pun, tetapi
    // meninggalkan dua baris riwayat yang membingungkan. UI sudah menolaknya;
    // pemeriksaan di sini menutup jalur lain (impor, kode masa depan).
    if (dariWalletId == keWalletId) {
      throw ArgumentError.value(
        keWalletId,
        'keWalletId',
        'Dompet asal dan tujuan tidak boleh sama.',
      );
    }
    if (nominal <= 0) {
      throw ArgumentError.value(
        nominal,
        'nominal',
        'Nominal transfer harus lebih besar dari nol.',
      );
    }

    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final waktu = terjadiPada.millisecondsSinceEpoch;

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.transfers)
          .insert(
            TransfersCompanion.insert(
              id: baru,
              dariWalletId: dariWalletId,
              keWalletId: keWalletId,
              nominal: nominal,
              catatan: Value(catatan),
              terjadiPada: waktu,
              dibuatPada: sekarang,
              diubahPada: sekarang,
            ),
          );
      return baru;
    }

    await (_db.update(_db.transfers)..where((t) => t.id.equals(id))).write(
      TransfersCompanion(
        dariWalletId: Value(dariWalletId),
        keWalletId: Value(keWalletId),
        nominal: Value(nominal),
        catatan: Value(catatan),
        terjadiPada: Value(waktu),
        diubahPada: Value(sekarang),
      ),
    );
    return id;
  }

  /// Tanggal transaksi paling awal, dipakai sebagai batas geser hari.
  Future<DateTime?> tanggalTerawal() async {
    final hasil = await _db
        .customSelect(
          'SELECT MIN(terjadi_pada) AS awal FROM transactions WHERE dihapus_pada IS NULL',
          readsFrom: {_db.transactions},
        )
        .getSingle();
    final nilai = hasil.data['awal'];
    if (nilai is! int) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  /// Hapus permanen semua transaksi (reset, bukan soft delete).
  Future<void> hapusSemua() async {
    LogDebug.instance.info('[aksi] hapus semua transaksi.');
    await _db.delete(_db.transactions).go();
    await _db.delete(_db.transfers).go();
  }
}
