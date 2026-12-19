import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';

/// Wallet access. The repository is the only door to the table.
class WalletRepository {
  WalletRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<Wallet>> watchActive() =>
      (_db.select(_db.wallets)
            ..where((t) => t.dihapusPada.isNull() & t.diarsipkan.equals(false))
            ..orderBy([
              (t) => OrderingTerm.asc(t.urutan),
              // Tie breaker: sequences can be twins (e.g. recovery results
              // backup or old data), and without this the card sequence can be
              // varies between readings.
              (t) => OrderingTerm.asc(t.dibuatPada),
            ]))
          .watch();

  Stream<List<Wallet>> watchAll() =>
      (_db.select(_db.wallets)
            ..where((t) => t.dihapusPada.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.urutan),
              (t) => OrderingTerm.asc(t.dibuatPada),
            ]))
          .watch();

  Future<Wallet?> search(String id) => (_db.select(
    _db.wallets,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<String> save({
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final urutan = await _orderFollowing();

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
              dibuatPada: now,
              diubahPada: now,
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
        diubahPada: Value(now),
      ),
    );
    return id;
  }

  /// Stores the order of wallet cards according to [ids], starting from 1.
  ///
  /// Entire write in one transaction: a half-finished sequence will
  /// makes cards in Home jump around when re-reading.
  Future<void> saveOrder(List<String> ids) async {
    LogDebug.instance.info('[aksi] urutkan dompet (${ids.length}).');
    await _db.transaction(() async {
      for (var i = 0; i < ids.length; i++) {
        await (_db.update(_db.wallets)..where((t) => t.id.equals(ids[i])))
            .write(WalletsCompanion(urutan: Value(i + 1)));
      }
    });
  }

  Future<int> _orderFollowing() async {
    final row = await _db.select(_db.wallets).get();
    if (row.isEmpty) return 0;
    return row.map((d) => d.urutan).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Soft delete. Transaction history remains intact and still counts on reports
  /// historical, but the wallet is missing from the new option.
  Future<void> delete(String id) async {
    LogDebug.instance.info('[aksi] hapus dompet.');
    final now = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.wallets)..where((t) => t.id.equals(id))).write(
      WalletsCompanion(dihapusPada: Value(now), diubahPada: Value(now)),
    );
  }

  Future<int> amountTransaction(String walletId) async {
    final results = await _db
        .customSelect(
          'SELECT COUNT(*) AS jumlah FROM transactions '
          'WHERE wallet_id = ? AND dihapus_pada IS NULL',
          variables: [Variable<String>(walletId)],
          readsFrom: {_db.transactions},
        )
        .getSingle();
    return results.read<int>('jumlah');
  }
}
