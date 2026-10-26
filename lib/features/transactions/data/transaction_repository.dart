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

  /// Catatan yang terakhir dipakai, terbaru dulu, tanpa duplikat.
  ///
  /// Dipakai sebagai isian cepat di bawah kolom catatan: kebiasaan mencatat
  /// berulang ("Ayam Sabana") tidak perlu diketik ulang. Sumbernya tabel
  /// transaksi, jadi catatan yang transaksinya dihapus ikut hilang dan tidak
  /// ada daftar terpisah yang bisa basi.
  Stream<List<String>> watchCatatanTerbaru({int batas = 15}) {
    return _db
        .customSelect(
          '''
SELECT catatan
FROM transactions
WHERE dihapus_pada IS NULL
  AND catatan IS NOT NULL
  AND TRIM(catatan) <> ''
GROUP BY catatan
ORDER BY MAX(terjadi_pada) DESC
LIMIT ?
''',
          variables: [Variable<int>(batas)],
          readsFrom: {_db.transactions},
        )
        .watch()
        .map((baris) => [for (final b in baris) b.read<String>('catatan')]);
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
