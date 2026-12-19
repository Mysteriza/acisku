import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// A target's deposit history is read in stages.
///
/// Without limits, open history sheets on targets used for years
/// pulls thousands of rows at once into memory.
void main() {
  late AppDatabase db;
  late GoalRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = GoalRepository(db);
  });

  tearDown(() => db.close());

  Future<String> targetBaru() => repo.save(
    nama: 'Motor Baru',
    targetNominal: 20000000,
    ikon: 'savings',
    warna: 0xFF1E6B4E,
  );

  test('tanpa batas seluruh riwayat terbaca', () async {
    final id = await targetBaru();
    for (var i = 0; i < 35; i++) {
      await repo.addFund(goalId: id, nominal: 1000);
    }

    expect(await repo.watchHistory(id).first, hasLength(35));
  });

  test('batas 30 hanya membaca 30 baris terbaru', () async {
    final id = await targetBaru();
    for (var i = 0; i < 35; i++) {
      await repo.addFund(goalId: id, nominal: 1000);
    }

    final stageFirst = await repo.watchHistory(id, limit: 30).first;
    expect(stageFirst, hasLength(30));

    // Increase the limit to read the next line, instead of repeating from the beginning.
    final stageSecond = await repo.watchHistory(id, limit: 60).first;
    expect(stageSecond, hasLength(35));
  });

  test('riwayat tetap terbaru dulu setelah dibatasi', () async {
    final id = await targetBaru();
    await repo.addFund(goalId: id, nominal: 5000);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.addFund(goalId: id, nominal: 7000);

    final row = await repo.watchHistory(id, limit: 1).first;

    expect(row, hasLength(1));
    expect(row.single.deposit.nominal, 7000);
  });
}
