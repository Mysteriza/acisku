import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';

/// Progres satu target tabungan.
typedef ProgresTarget = ({int terkumpul, int target});

class GoalRepository {
  GoalRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<TargetTabungan>> watchAktif() =>
      (_db.select(_db.savingGoals)
            ..where((t) => t.dihapusPada.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.dibuatPada)]))
          .watch();

  Stream<List<ProgresTarget>> watchProgres() {
    return _db
        .customSelect(
          '''
SELECT g.id AS goal_id,
       COALESCE(SUM(c.nominal), 0) AS terkumpul,
       g.target_nominal AS target
FROM saving_goals g
LEFT JOIN saving_contributions c
       ON c.goal_id = g.id AND c.dihapus_pada IS NULL
WHERE g.dihapus_pada IS NULL
GROUP BY g.id
''',
          readsFrom: {_db.savingGoals, _db.savingContributions},
        )
        .watch()
        .map(
          (baris) => baris
              .map(
                (r) => (
                  terkumpul: r.read<int>('terkumpul'),
                  target: r.read<int>('target'),
                ),
              )
              .toList(),
        );
  }

  Stream<List<KontribusiTabungan>> watchKontribusi(String goalId) =>
      (_db.select(_db.savingContributions)
            ..where((t) => t.dihapusPada.isNull() & t.goalId.equals(goalId))
            ..orderBy([(t) => OrderingTerm.desc(t.terjadiPada)]))
          .watch();

  Future<String> simpan({
    String? id,
    required String nama,
    required int targetNominal,
    DateTime? tenggat,
    required String ikon,
    required int warna,
  }) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;

    if (id == null) {
      final baru = _uuid.v4();
      await _db
          .into(_db.savingGoals)
          .insert(
            SavingGoalsCompanion.insert(
              id: baru,
              nama: nama,
              targetNominal: targetNominal,
              tenggat: Value(tenggat?.millisecondsSinceEpoch),
              ikon: Value(ikon),
              warna: Value(warna),
              dibuatPada: sekarang,
              diubahPada: sekarang,
            ),
          );
      return baru;
    }

    await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
      SavingGoalsCompanion(
        nama: Value(nama),
        targetNominal: Value(targetNominal),
        tenggat: Value(tenggat?.millisecondsSinceEpoch),
        ikon: Value(ikon),
        warna: Value(warna),
        diubahPada: Value(sekarang),
      ),
    );
    return id;
  }

  /// Menambah dana dari sebuah dompet, lalu menandai target tercapai bila
  /// progresnya sudah memenuhi target.
  Future<void> tambahDana({
    required String goalId,
    required String walletId,
    required int nominal,
    String? catatan,
    DateTime? terjadiPada,
  }) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final waktu = (terjadiPada ?? DateTime.now()).millisecondsSinceEpoch;

    await _db.transaction(() async {
      await _db
          .into(_db.savingContributions)
          .insert(
            SavingContributionsCompanion.insert(
              id: _uuid.v4(),
              goalId: goalId,
              walletId: walletId,
              nominal: nominal,
              catatan: Value(catatan),
              terjadiPada: waktu,
              dibuatPada: sekarang,
              diubahPada: sekarang,
            ),
          );

      final target = await (_db.select(
        _db.savingGoals,
      )..where((t) => t.id.equals(goalId))).getSingle();
      final terkumpul = await _totalKontribusi(goalId);

      if (terkumpul >= target.targetNominal && target.tercapaiPada == null) {
        await (_db.update(_db.savingGoals)..where((t) => t.id.equals(goalId)))
            .write(SavingGoalsCompanion(tercapaiPada: Value(sekarang)));
      }
    });
  }

  Future<int> _totalKontribusi(String goalId) async {
    final hasil = await _db
        .customSelect(
          'SELECT COALESCE(SUM(nominal), 0) AS total FROM saving_contributions '
          'WHERE goal_id = ? AND dihapus_pada IS NULL',
          variables: [Variable<String>(goalId)],
          readsFrom: {_db.savingContributions},
        )
        .getSingle();
    return hasil.read<int>('total');
  }

  Future<void> hapus(String id) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
      SavingGoalsCompanion(
        dihapusPada: Value(sekarang),
        diubahPada: Value(sekarang),
      ),
    );
  }
}
