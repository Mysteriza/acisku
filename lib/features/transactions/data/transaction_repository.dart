import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';

/// Baris transaksi lengkap dengan kategori dan dompetnya, supaya UI tidak
/// perlu query tambahan per baris.
typedef BarisTransaksi = ({
  Transaksi transaksi,
  Kategori kategori,
  Dompet dompet,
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

  JoinedSelectStatement<HasResultSet, dynamic> _dasar() {
    return _db.select(_db.transactions).join([
      innerJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.transactions.categoryId),
      ),
      innerJoin(
        _db.wallets,
        _db.wallets.id.equalsExp(_db.transactions.walletId),
      ),
    ]);
  }

  List<BarisTransaksi> _petakan(List<TypedResult> baris) {
    return baris
        .map(
          (r) => (
            transaksi: r.readTable(_db.transactions),
            kategori: r.readTable(_db.categories),
            dompet: r.readTable(_db.wallets),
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

  Future<String> simpan({
    String? id,
    required String tipe,
    required int nominal,
    required String walletId,
    required String categoryId,
    String? catatan,
    required DateTime terjadiPada,
    String sumber = SumberTransaksi.manual,
  }) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final waktu = terjadiPada.millisecondsSinceEpoch;

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: baru,
              tipe: tipe,
              nominal: nominal,
              walletId: walletId,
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
        categoryId: Value(categoryId),
        catatan: Value(catatan),
        terjadiPada: Value(waktu),
        diubahPada: Value(sekarang),
      ),
    );
    return id;
  }

  Future<void> hapus(String id) async {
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
    await _db.delete(_db.transactions).go();
    await _db.delete(_db.transfers).go();
  }
}
