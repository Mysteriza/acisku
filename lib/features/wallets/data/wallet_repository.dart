import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';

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
    LogDebug.instance.info(
      '[aksi] simpan dompet (${id == null ? 'baru' : 'ubah'}).',
    );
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

  /// Menyimpan urutan kartu dompet sesuai [ids], mulai dari 1.
  ///
  /// Seluruh penulisan dalam satu transaksi: urutan yang setengah jadi akan
  /// membuat kartu di Beranda melompat-lompat saat dibaca ulang.
  Future<void> simpanUrutan(List<String> ids) async {
    LogDebug.instance.info('[aksi] urutkan dompet (${ids.length}).');
    await _db.transaction(() async {
      for (var i = 0; i < ids.length; i++) {
        await (_db.update(_db.wallets)..where((t) => t.id.equals(ids[i])))
            .write(WalletsCompanion(urutan: Value(i + 1)));
      }
    });
  }

  Future<int> _urutanBerikut() async {
    final baris = await _db.select(_db.wallets).get();
    if (baris.isEmpty) return 0;
    return baris.map((d) => d.urutan).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Soft delete. Riwayat transaksi tetap utuh dan tetap dihitung pada laporan
  /// historis, tetapi dompet hilang dari pilihan baru.
  Future<void> hapus(String id) async {
    LogDebug.instance.info('[aksi] hapus dompet.');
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
}
