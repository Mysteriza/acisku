import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';

/// Category access. Default categories should not be deleted.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<Category>> watchAll() =>
      (_db.select(_db.categories)
            ..where((t) => t.dihapusPada.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.tipe),
              (t) => OrderingTerm.asc(t.urutan),
            ]))
          .watch();

  Future<String> save({
    String? id,
    required String nama,
    required String tipe,
    required String ikon,
    required int warna,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan kategori $tipe (${id == null ? 'baru' : 'ubah'}).',
    );
    final now = DateTime.now().millisecondsSinceEpoch;

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: baru,
              nama: nama,
              tipe: tipe,
              ikon: ikon,
              warna: warna,
              urutan: Value(await _orderFollowing(tipe)),
              dibuatPada: now,
              diubahPada: now,
            ),
          );
      return baru;
    }

    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        nama: Value(nama),
        ikon: Value(ikon),
        warna: Value(warna),
        diubahPada: Value(now),
      ),
    );
    return id;
  }

  Future<int> _orderFollowing(String tipe) async {
    final row = await (_db.select(
      _db.categories,
    )..where((t) => t.dihapusPada.isNull() & t.tipe.equals(tipe))).get();
    if (row.isEmpty) return 0;
    return row.map((k) => k.urutan).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Category names must be unique per type among those that have not been removed.
  Future<bool> nameUsed(String nama, String tipe, {String? exceptId}) async {
    final row =
        await (_db.select(_db.categories)..where(
              (t) =>
                  t.dihapusPada.isNull() &
                  t.tipe.equals(tipe) &
                  t.nama.lower().equals(nama.toLowerCase()),
            ))
            .get();
    return row.any((k) => k.id != exceptId);
  }

  /// Delete categories, both built-in and user-defined.
  ///
  /// Deletion is soft: old transactions keep pointing to this row
  /// so history and reports remain unchanged, while categories disappear from
  /// new choice.
  Future<void> delete(String id) async {
    LogDebug.instance.info('[aksi] hapus kategori.');
    final now = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(dihapusPada: Value(now), diubahPada: Value(now)),
    );
  }

  Future<int> amountTransaction(String categoryId) async {
    final results = await _db
        .customSelect(
          'SELECT COUNT(*) AS jumlah FROM transactions '
          'WHERE category_id = ? AND dihapus_pada IS NULL',
          variables: [Variable<String>(categoryId)],
          readsFrom: {_db.transactions},
        )
        .getSingle();
    return results.read<int>('jumlah');
  }
}
