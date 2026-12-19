import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';

/// Progres satu target tabungan, dirujuk lewat id targetnya.
typedef ProgresTarget = ({
  String goalId,
  String nama,
  int terkumpul,
  int target,
});

/// Satu baris riwayat tabungan: setoran dan dompet asalnya.
typedef BarisSetoran = ({KontribusiTabungan setoran, String? namaDompet});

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
       g.nama AS nama,
       COALESCE(c.total, 0) - COALESCE(p.total, 0) AS terkumpul,
       g.target_nominal AS target
FROM saving_goals g
LEFT JOIN (
  SELECT goal_id, SUM(nominal) AS total
  FROM saving_contributions
  WHERE dihapus_pada IS NULL
  GROUP BY goal_id
) c ON c.goal_id = g.id
LEFT JOIN (
  SELECT goal_id, SUM(nominal) AS total
  FROM transactions
  WHERE dihapus_pada IS NULL AND tipe = 'pengeluaran' AND goal_id IS NOT NULL
  GROUP BY goal_id
) p ON p.goal_id = g.id
WHERE g.dihapus_pada IS NULL
''',
          readsFrom: {
            _db.savingGoals,
            _db.savingContributions,
            _db.transactions,
          },
        )
        .watch()
        .map(
          (baris) => baris
              .map(
                (r) => (
                  goalId: r.read<String>('goal_id'),
                  nama: r.read<String>('nama'),
                  terkumpul: r.read<int>('terkumpul'),
                  target: r.read<int>('target'),
                ),
              )
              .toList(),
        );
  }

  /// Riwayat setoran sebuah target, terbaru dulu, lengkap dengan nama dompet.
  ///
  /// Dompet boleh kosong (setoran tanpa memotong saldo), jadi join-nya harus
  /// left outer — inner join akan menghilangkan baris tersebut dari riwayat.
  ///
  /// [batas] memotong jumlah baris yang dibaca. Riwayat sebuah target bisa
  /// berisi ribuan setoran harian; tanpa batas, seluruh tabel masuk ke memori
  /// setiap kali lembar riwayat dibuka. Lembar riwayat memintanya bertahap.
  Stream<List<BarisSetoran>> watchRiwayat(String goalId, {int? batas}) {
    final kueri =
        _db.select(_db.savingContributions).join([
            leftOuterJoin(
              _db.wallets,
              _db.wallets.id.equalsExp(_db.savingContributions.walletId),
            ),
          ])
          ..where(
            _db.savingContributions.dihapusPada.isNull() &
                _db.savingContributions.goalId.equals(goalId),
          )
          ..orderBy([
            OrderingTerm.desc(_db.savingContributions.terjadiPada),
            OrderingTerm.desc(_db.savingContributions.dibuatPada),
          ]);

    if (batas != null) kueri.limit(batas);

    return kueri.watch().map(
      (baris) => baris
          .map(
            (r) => (
              setoran: r.readTable(_db.savingContributions),
              namaDompet: r.readTableOrNull(_db.wallets)?.nama,
            ),
          )
          .toList(),
    );
  }

  Future<String> simpan({
    String? id,
    required String nama,
    required int targetNominal,
    DateTime? tenggat,
    required String ikon,
    required int warna,
  }) async {
    LogDebug.instance.info(
      '[aksi] simpan target (${id == null ? 'baru' : 'ubah'}).',
    );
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

  /// Menambah dana ke target, lalu menandai target tercapai bila progresnya
  /// sudah memenuhi target.
  ///
  /// [walletId] opsional: bila kosong, dana dianggap sudah dimiliki di luar
  /// dompet mana pun (misal uang tunai yang belum dicatat), jadi tidak ada
  /// saldo dompet yang berkurang.
  Future<void> tambahDana({
    required String goalId,
    String? walletId,
    required int nominal,
    String? catatan,
    DateTime? terjadiPada,
  }) async {
    LogDebug.instance.info('[aksi] tambah dana target.');
    await _catatSetoran(
      goalId: goalId,
      walletId: walletId,
      nominal: nominal,
      catatan: catatan,
      terjadiPada: terjadiPada,
    );
  }

  /// Menarik dana dari target dan mengembalikannya ke dompet.
  ///
  /// Setoran disimpan sebagai nominal negatif. Saldo dompet dihitung dari
  /// `- SUM(nominal setoran)`, jadi angka negatif otomatis menambah saldo
  /// dompet tujuan tanpa tabel baru.
  Future<void> tarikDana({
    required String goalId,
    String? walletId,
    required int nominal,
    String? catatan,
    DateTime? terjadiPada,
  }) async {
    LogDebug.instance.info('[aksi] tarik dana target.');
    if (nominal <= 0) return;
    await _catatSetoran(
      goalId: goalId,
      walletId: walletId,
      nominal: -nominal,
      catatan: catatan,
      terjadiPada: terjadiPada,
    );
  }

  /// Menyetel total tabungan menjadi [saldoBaru].
  ///
  /// Selisihnya dicatat sebagai satu baris penyesuaian tanpa dompet, sehingga
  /// saldo dompet mana pun tidak ikut berubah.
  Future<void> sesuaikanSaldo({
    required String goalId,
    required int saldoBaru,
  }) async {
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final selisih = saldoBaru - await _saldoTerkumpul(goalId);
    if (selisih == 0) return;

    await _catatSetoran(
      goalId: goalId,
      nominal: selisih,
      catatan: 'Penyesuaian saldo',
      sekarang: sekarang,
    );
  }

  Future<void> _catatSetoran({
    required String goalId,
    required int nominal,
    String? walletId,
    String? catatan,
    DateTime? terjadiPada,
    int? sekarang,
  }) async {
    final waktuSekarang = sekarang ?? DateTime.now().millisecondsSinceEpoch;
    final waktu = (terjadiPada ?? DateTime.now()).millisecondsSinceEpoch;

    await _db.transaction(() async {
      await _db
          .into(_db.savingContributions)
          .insert(
            SavingContributionsCompanion.insert(
              id: _uuid.v4(),
              goalId: goalId,
              walletId: Value(walletId),
              nominal: nominal,
              catatan: Value(catatan),
              terjadiPada: waktu,
              dibuatPada: waktuSekarang,
              diubahPada: waktuSekarang,
            ),
          );
      await _perbaruiTercapai(goalId);
    });
  }

  /// Menghapus satu setoran. Uangnya otomatis kembali ke dompet asal karena
  /// saldo dompet hanya menjumlahkan setoran yang belum dihapus.
  Future<void> hapusSetoran(String id) async {
    LogDebug.instance.info('[aksi] hapus setoran target.');
    final sekarang = DateTime.now().millisecondsSinceEpoch;
    final setoran = await (_db.select(
      _db.savingContributions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (setoran == null) return;

    await _db.transaction(() async {
      await (_db.update(
        _db.savingContributions,
      )..where((t) => t.id.equals(id))).write(
        SavingContributionsCompanion(
          dihapusPada: Value(sekarang),
          diubahPada: Value(sekarang),
        ),
      );
      await _perbaruiTercapai(setoran.goalId);
    });
  }

  /// Menyelaraskan penanda "tercapai" dengan total terkumpul saat ini.
  Future<void> _perbaruiTercapai(String goalId) async {
    final target = await (_db.select(
      _db.savingGoals,
    )..where((t) => t.id.equals(goalId))).getSingle();
    final terkumpul = await _saldoTerkumpul(goalId);
    final tercapai = terkumpul >= target.targetNominal;

    // Penarikan dana bisa membuat target kembali belum tercapai, jadi penanda
    // harus bisa dilepas, bukan hanya dipasang sekali.
    if (tercapai && target.tercapaiPada == null) {
      await (_db.update(
        _db.savingGoals,
      )..where((t) => t.id.equals(goalId))).write(
        SavingGoalsCompanion(
          tercapaiPada: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    } else if (!tercapai && target.tercapaiPada != null) {
      await (_db.update(_db.savingGoals)..where((t) => t.id.equals(goalId)))
          .write(const SavingGoalsCompanion(tercapaiPada: Value(null)));
    }
  }

  /// Saldo tabungan saat ini: setoran aktif dikurangi pengeluaran yang dibayar
  /// dari target ini.
  ///
  /// Nama lama `_totalKontribusi` tidak lagi tepat: sejak pengeluaran bisa
  /// bersumber dari tabungan, angka setoran saja tidak mewakili dana yang masih
  /// ada.
  Future<int> _saldoTerkumpul(String goalId) async {
    final hasil = await _db
        .customSelect(
          '''
SELECT
  COALESCE((SELECT SUM(nominal) FROM saving_contributions
      WHERE goal_id = ? AND dihapus_pada IS NULL), 0)
  - COALESCE((SELECT SUM(nominal) FROM transactions
      WHERE goal_id = ? AND tipe = 'pengeluaran' AND dihapus_pada IS NULL), 0)
  AS total
''',
          variables: [Variable<String>(goalId), Variable<String>(goalId)],
          readsFrom: {_db.savingContributions, _db.transactions},
        )
        .getSingle();
    return hasil.read<int>('total');
  }

  /// Menghapus target **beserta seluruh setorannya**, dan mengembalikan dana
  /// ke dompet asalnya.
  ///
  /// Saldo dompet dihitung dari setoran yang belum dihapus (lihat
  /// `_sqlSaldoDompet`), jadi menandai setoran terhapus otomatis mengembalikan
  /// uangnya ke dompet yang dulu menjadi sumbernya — tanpa memindahkan angka ke
  /// tabel lain dan tanpa uang yang tiba-tiba hilang.
  ///
  /// Setoran **tanpa dompet** tidak memengaruhi dompet mana pun sejak awal
  /// (uangnya dianggap sudah dimiliki di luar dompet), jadi tidak ada yang
  /// dikembalikan; barisnya tetap ditandai terhapus bersama targetnya.
  /// Keduanya dikerjakan dalam satu transaksi: gagal di tengah berarti tidak
  /// ada yang berubah.
  Future<void> hapus(String id) async {
    LogDebug.instance.info('[aksi] hapus target.');
    final sekarang = DateTime.now().millisecondsSinceEpoch;

    await _db.transaction(() async {
      await (_db.update(
        _db.savingContributions,
      )..where((t) => t.goalId.equals(id) & t.dihapusPada.isNull())).write(
        SavingContributionsCompanion(
          dihapusPada: Value(sekarang),
          diubahPada: Value(sekarang),
        ),
      );

      await (_db.update(_db.savingGoals)..where((t) => t.id.equals(id))).write(
        SavingGoalsCompanion(
          dihapusPada: Value(sekarang),
          diubahPada: Value(sekarang),
        ),
      );
    });
  }

  /// Total dana yang akan kembali ke dompet bila target ini dihapus, dikelompok
  /// per dompet. Dipakai layar konfirmasi supaya akibatnya jelas sebelum
  /// pengguna menekan hapus.
  Future<Map<String, int>> danaKembaliPerDompet(String goalId) async {
    final baris = await _db
        .customSelect(
          'SELECT wallet_id, COALESCE(SUM(nominal), 0) AS jumlah '
          'FROM saving_contributions '
          'WHERE goal_id = ? AND dihapus_pada IS NULL AND wallet_id IS NOT NULL '
          'GROUP BY wallet_id',
          variables: [Variable<String>(goalId)],
          readsFrom: {_db.savingContributions},
        )
        .get();
    return {
      for (final b in baris)
        if (b.read<int>('jumlah') != 0)
          b.read<String>('wallet_id'): b.read<int>('jumlah'),
    };
  }
}
