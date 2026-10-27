import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Riwayat setoran sebuah target dibaca bertahap.
///
/// Tanpa batas, membuka lembar riwayat pada target yang dipakai bertahun-tahun
/// menarik ribuan baris sekaligus ke memori.
void main() {
  late AppDatabase db;
  late GoalRepository repo;

  setUp(() {
    db = AppDatabase.memori();
    repo = GoalRepository(db);
  });

  tearDown(() => db.close());

  Future<String> targetBaru() => repo.simpan(
    nama: 'Motor Baru',
    targetNominal: 20000000,
    ikon: 'savings',
    warna: 0xFF1E6B4E,
  );

  test('tanpa batas seluruh riwayat terbaca', () async {
    final id = await targetBaru();
    for (var i = 0; i < 35; i++) {
      await repo.tambahDana(goalId: id, nominal: 1000);
    }

    expect(await repo.watchRiwayat(id).first, hasLength(35));
  });

  test('batas 30 hanya membaca 30 baris terbaru', () async {
    final id = await targetBaru();
    for (var i = 0; i < 35; i++) {
      await repo.tambahDana(goalId: id, nominal: 1000);
    }

    final tahapPertama = await repo.watchRiwayat(id, batas: 30).first;
    expect(tahapPertama, hasLength(30));

    // Menambah batas membaca baris berikutnya, bukan mengulang dari awal.
    final tahapKedua = await repo.watchRiwayat(id, batas: 60).first;
    expect(tahapKedua, hasLength(35));
  });

  test('riwayat tetap terbaru dulu setelah dibatasi', () async {
    final id = await targetBaru();
    await repo.tambahDana(goalId: id, nominal: 5000);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.tambahDana(goalId: id, nominal: 7000);

    final baris = await repo.watchRiwayat(id, batas: 1).first;

    expect(baris, hasLength(1));
    expect(baris.single.setoran.nominal, 7000);
  });
}
