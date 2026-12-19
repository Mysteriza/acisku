import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/stream_providers.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:acisku/services/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dana target yang dicatat tanpa dompet tidak boleh mengubah saldo dompet,
/// sementara dana yang diambil dari dompet tetap memotongnya.
void main() {
  late AppDatabase db;
  late GoalRepository target;
  late WalletRepository dompet;

  setUp(() {
    db = AppDatabase.memori();
    target = GoalRepository(db);
    dompet = WalletRepository(db);
  });

  tearDown(() => db.close());

  Future<String> dompetBaru() => dompet.simpan(
    nama: 'Tunai',
    tipe: TipeDompet.tunai,
    saldoAwal: 1000000,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> targetBaru({int nominal = 500000}) => target.simpan(
    nama: 'Liburan',
    targetNominal: nominal,
    ikon: 'flight',
    warna: 0xFF1E6B4E,
  );

  Future<int> terkumpul(String goalId) async {
    final baris = await target.watchProgres().first;
    return baris.firstWhere((p) => p.goalId == goalId).terkumpul;
  }

  test('dana tanpa dompet menambah progres tanpa mengubah saldo', () async {
    final walletId = await dompetBaru();
    final goalId = await targetBaru();
    final saldoAwal = await db.saldoWallet(walletId);

    await target.tambahDana(goalId: goalId, nominal: 150000);

    expect(await terkumpul(goalId), 150000);
    expect(
      await db.saldoWallet(walletId),
      saldoAwal,
      reason: 'tanpa dompet berarti tidak ada saldo yang dipotong',
    );
  });

  test('dana dari dompet memotong saldo dompet', () async {
    final walletId = await dompetBaru();
    final goalId = await targetBaru();
    final saldoAwal = await db.saldoWallet(walletId);

    await target.tambahDana(
      goalId: goalId,
      walletId: walletId,
      nominal: 200000,
    );

    expect(await terkumpul(goalId), 200000);
    expect(await db.saldoWallet(walletId), saldoAwal - 200000);
  });

  test('dana awal saat membuat target langsung tercatat', () async {
    final goalId = await targetBaru();

    await target.tambahDana(goalId: goalId, nominal: 50000);

    expect(await terkumpul(goalId), 50000);
    final kontribusi = await db.select(db.savingContributions).get();
    expect(kontribusi.single.walletId, isNull);
  });

  test('dana target ikut dihitung ke Total Saldo seperti dompet', () async {
    final walletId = await dompetBaru();
    final goalId = await targetBaru();

    await target.tambahDana(
      goalId: goalId,
      walletId: walletId,
      nominal: 200000,
    );

    final progres = await target.watchProgres().first;
    final komponen = susunKomponenSaldo(
      await db.watchSaldoSemua().first,
      progres,
    );

    expect(progres.single.nama, 'Liburan');
    expect(progres.single.terkumpul, 200000);
    expect(await db.saldoWallet(walletId), 800000);
    expect(totalKomponenSaldo(komponen), 1000000);
    expect(
      teksRingkasanSaldo(komponen),
      'Tunai: Rp800.000\nLiburan: Rp200.000\nTotal: Rp1.000.000',
    );

    final tanpaTarget = susunKomponenSaldo(
      await db.watchSaldoSemua().first,
      progres,
      sertakanTarget: false,
    );
    expect(totalKomponenSaldo(tanpaTarget), 800000);
    expect(teksRingkasanSaldo(tanpaTarget), isNot(contains('Liburan')));
  });

  test('tarik, setel, dan hapus target menjaga Total Saldo', () async {
    final walletId = await dompetBaru();
    final goalId = await targetBaru();

    await target.tambahDana(
      goalId: goalId,
      walletId: walletId,
      nominal: 300000,
    );
    await target.tarikDana(goalId: goalId, walletId: walletId, nominal: 100000);
    expect(await db.saldoWallet(walletId), 800000);

    await target.sesuaikanSaldo(goalId: goalId, saldoBaru: 350000);
    var komponen = susunKomponenSaldo(
      await db.watchSaldoSemua().first,
      await target.watchProgres().first,
    );
    expect(totalKomponenSaldo(komponen), 1150000);

    await target.hapus(goalId);
    komponen = susunKomponenSaldo(
      await db.watchSaldoSemua().first,
      await target.watchProgres().first,
    );
    expect(await db.saldoWallet(walletId), 1000000);
    expect(totalKomponenSaldo(komponen), 1000000);
  });

  test('progres dirujuk lewat id target, bukan nominal', () async {
    // Dua target dengan nominal sama tetap punya progres masing-masing.
    final a = await targetBaru(nominal: 300000);
    final b = await targetBaru(nominal: 300000);

    await target.tambahDana(goalId: a, nominal: 75000);

    expect(await terkumpul(a), 75000);
    expect(await terkumpul(b), 0);
  });
}
