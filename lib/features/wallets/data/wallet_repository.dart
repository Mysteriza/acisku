import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';

/// Akses dompet. Repository adalah satu-satunya pintu ke tabel.
class WalletRepository {
  WalletRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<Dompet>> watchAktif() =>
      (_db.select(_db.wallets)
            ..where((t) => t.dihapusPada.isNull() & t.diarsipkan.equals(false))
            ..orderBy([
              (t) => OrderingTerm.asc(t.urutan),
              // Pemecah seri: urutan bisa kembar (mis. hasil pemulihan
              // cadangan atau data lama), dan tanpa ini urutan kartu bisa
              // berubah-ubah antar pembacaan.
              (t) => OrderingTerm.asc(t.dibuatPada),
            ]))
          .watch();

  Stream<List<Dompet>> watchSemua() =>
      (_db.select(_db.wallets)
            ..where((t) => t.dihapusPada.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.urutan),
              (t) => OrderingTerm.asc(t.dibuatPada),
            ]))
          .watch();

  Future<Dompet?> cari(String id) => (_db.select(
    _db.wallets,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<String> simpan({
    String? id,
    required String nama,
    required String tipe,
    required int saldoAwal,
    required String ikon,
    required int warna,
  }) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final urutan = await _urutanBerikut();

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.wallets)
          .insert(
            WalletsCompanion.insert(
              id: baru,
              nama: nama,
              tipe: Value(tipe),
              saldoAwal: Value(saldoAwal),
              ikon: Value(ikon),
              warna: Value(warna),
              urutan: Value(urutan),
              dibuatPada: sekarang,
              diubahPada: sekarang,
            ),
          );
      return baru;
    }

    await (_db.update(_db.wallets)..where((t) => t.id.equals(id))).write(
      WalletsCompanion(
        nama: Value(nama),
        tipe: Value(tipe),
        saldoAwal: Value(saldoAwal),
        ikon: Value(ikon),
        warna: Value(warna),
        diubahPada: Value(sekarang),
      ),
    );
    return id;
  }

  Future<int> _urutanBerikut() async {
    final baris = await _db.select(_db.wallets).get();
    if (baris.isEmpty) return 0;
    return baris.map((d) => d.urutan).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Soft delete. Riwayat transaksi tetap utuh dan tetap dihitung pada laporan
  /// historis, tetapi dompet hilang dari pilihan baru.
  Future<void> hapus(String id) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.wallets)..where((t) => t.id.equals(id))).write(
      WalletsCompanion(
        dihapusPada: Value(sekarang),
        diubahPada: Value(sekarang),
      ),
    );
  }

  Future<int> jumlahTransaksi(String walletId) async {
    final hasil = await _db
        .customSelect(
          'SELECT COUNT(*) AS jumlah FROM transactions '
          'WHERE wallet_id = ? AND dihapus_pada IS NULL',
          variables: [Variable<String>(walletId)],
          readsFrom: {_db.transactions},
        )
        .getSingle();
    return hasil.read<int>('jumlah');
  }

  Future<void> setArsip(String id, bool arsip) async {
    await (_db.update(_db.wallets)..where((t) => t.id.equals(id))).write(
      WalletsCompanion(
        diarsipkan: Value(arsip),
        diubahPada: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }
}
