import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';

/// Akses kategori. Kategori bawaan tidak boleh dihapus.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<Kategori>> watchSemua() =>
      (_db.select(_db.categories)
            ..where((t) => t.dihapusPada.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.tipe),
              (t) => OrderingTerm.asc(t.urutan),
            ]))
          .watch();

  Stream<List<Kategori>> watchTipe(String tipe) =>
      (_db.select(_db.categories)
            ..where((t) => t.dihapusPada.isNull() & t.tipe.equals(tipe))
            ..orderBy([(t) => OrderingTerm.asc(t.urutan)]))
          .watch();

  Future<String> simpan({
    String? id,
    required String nama,
    required String tipe,
    required String ikon,
    required int warna,
  }) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;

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
              urutan: Value(await _urutanBerikut(tipe)),
              dibuatPada: sekarang,
              diubahPada: sekarang,
            ),
          );
      return baru;
    }

    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        nama: Value(nama),
        ikon: Value(ikon),
        warna: Value(warna),
        diubahPada: Value(sekarang),
      ),
    );
    return id;
  }

  Future<int> _urutanBerikut(String tipe) async {
    final baris = await (_db.select(
      _db.categories,
    )..where((t) => t.dihapusPada.isNull() & t.tipe.equals(tipe))).get();
    if (baris.isEmpty) return 0;
    return baris.map((k) => k.urutan).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Nama kategori harus unik per tipe di antara yang belum dihapus.
  Future<bool> namaTerpakai(
    String nama,
    String tipe, {
    String? kecualiId,
  }) async {
    final baris =
        await (_db.select(_db.categories)..where(
              (t) =>
                  t.dihapusPada.isNull() &
                  t.tipe.equals(tipe) &
                  t.nama.lower().equals(nama.toLowerCase()),
            ))
            .get();
    return baris.any((k) => k.id != kecualiId);
  }

  /// Menghapus kategori. Mengembalikan `false` bila kategori bawaan.
  Future<bool> hapus(String id) async {
    final kategori = await (_db.select(
      _db.categories,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (kategori == null || kategori.bawaan) return false;

    final sekarang = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        dihapusPada: Value(sekarang),
        diubahPada: Value(sekarang),
      ),
    );
    return true;
  }

  Future<int> jumlahTransaksi(String categoryId) async {
    final hasil = await _db
        .customSelect(
          'SELECT COUNT(*) AS jumlah FROM transactions '
          'WHERE category_id = ? AND dihapus_pada IS NULL',
          variables: [Variable<String>(categoryId)],
          readsFrom: {_db.transactions},
        )
        .getSingle();
    return hasil.read<int>('jumlah');
  }
}
