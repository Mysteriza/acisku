import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

/// Saldo dompet = saldo awal + pemasukan − pengeluaran + transfer masuk −
/// transfer keluar − setoran tabungan aktif.
///
/// Kueri ini sekarang menggabungkan empat agregat lewat `GROUP BY` + `LEFT
/// JOIN`. Uji ini menjaga agar penggantian itu tidak diam-diam menghilangkan
/// salah satu sumber — kesalahan di sini berarti angka uang yang salah.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late TransactionRepository transaksi;
  late GoalRepository target;

  setUp(() {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    transaksi = TransactionRepository(db);
    target = GoalRepository(db);
  });

  tearDown(() => db.close());

  Future<String> dompetBaru(String nama, {int saldoAwal = 0}) => dompet.simpan(
    nama: nama,
    tipe: TipeDompet.tunai,
    saldoAwal: saldoAwal,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> kategori(String tipe) async {
    final baris = await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(tipe))).get();
    return baris.first.id;
  }

  Future<int> saldo(String walletId) => db.saldoWallet(walletId);

  test('dompet tanpa transaksi memakai saldo awal', () async {
    final id = await dompetBaru('Tunai', saldoAwal: 250000);
    expect(await saldo(id), 250000);
  });

  test('pemasukan dan pengeluaran dijumlahkan dengan tanda yang benar', () async {
    final id = await dompetBaru('Tunai', saldoAwal: 100000);
    await transaksi.simpan(
      tipe: TipeTransaksi.pemasukan,
      nominal: 50000,
      walletId: id,
      categoryId: await kategori(TipeTransaksi.pemasukan),
      terjadiPada: DateTime(2026, 3, 10),
    );
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 30000,
      walletId: id,
      categoryId: await kategori(TipeTransaksi.pengeluaran),
      terjadiPada: DateTime(2026, 3, 11),
    );

    expect(await saldo(id), 120000);
  });

  test('transfer keluar dan masuk dihitung di kedua dompet', () async {
    final tunai = await dompetBaru('Tunai', saldoAwal: 200000);
    final jago = await dompetBaru('Jago', saldoAwal: 50000);

    await transaksi.simpanTransfer(
      dariWalletId: tunai,
      keWalletId: jago,
      nominal: 75000,
      terjadiPada: DateTime(2026, 3, 10),
    );

    expect(await saldo(tunai), 125000);
    expect(await saldo(jago), 125000);
  });

  test('setoran tabungan mengurangi dompet asal, penarikan mengembalikannya', () async {
    final id = await dompetBaru('Tunai', saldoAwal: 500000);
    final goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 1000000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    await target.tambahDana(goalId: goalId, walletId: id, nominal: 150000);
    expect(await saldo(id), 350000);

    await target.tarikDana(goalId: goalId, walletId: id, nominal: 50000);
    expect(await saldo(id), 400000);
  });

  test('setoran tanpa dompet asal tidak mengubah saldo mana pun', () async {
    final id = await dompetBaru('Tunai', saldoAwal: 100000);
    final goalId = await target.simpan(
      nama: 'Liburan',
      targetNominal: 500000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    await target.tambahDana(goalId: goalId, nominal: 75000);

    expect(await saldo(id), 100000);
  });

  test('data terhapus lunak tidak ikut dihitung', () async {
    final id = await dompetBaru('Tunai', saldoAwal: 100000);
    final tx = await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 40000,
      walletId: id,
      categoryId: await kategori(TipeTransaksi.pengeluaran),
      terjadiPada: DateTime(2026, 3, 10),
    );
    await transaksi.hapus(tx);
    expect(await saldo(id), 100000);

    final transfer = await transaksi.simpanTransfer(
      dariWalletId: id,
      keWalletId: await dompetBaru('Jago'),
      nominal: 20000,
      terjadiPada: DateTime(2026, 3, 11),
    );
    // Transfer tidak punya `hapus()` sendiri; tandai terhapus seperti yang
    // dilakukan fitur penghapusan.
    await (db.update(db.transfers)..where((t) => t.id.equals(transfer))).write(
      const TransfersCompanion(dihapusPada: Value(1)),
    );
    expect(await saldo(id), 100000);
  });

  test('dompet arsip tidak muncul, saldonya tidak bocor ke dompet lain', () async {
    final tunai = await dompetBaru('Tunai', saldoAwal: 100000);
    final lama = await dompetBaru('Lama', saldoAwal: 900000);
    await (db.update(db.wallets)..where((w) => w.id.equals(lama))).write(
      const WalletsCompanion(diarsipkan: Value(true)),
    );

    final semua = await db.watchSaldoSemua().first;
    expect(semua.map((s) => s.walletId), [tunai]);
    expect(semua.single.saldo, 100000);
  });

  test('semua sumber digabung menghasilkan angka yang sama dengan hitungan manual', () async {
    final id = await dompetBaru('Campur', saldoAwal: 1000000);
    final lain = await dompetBaru('Lain', saldoAwal: 0);
    final goalId = await target.simpan(
      nama: 'Motor',
      targetNominal: 5000000,
      ikon: 'savings',
      warna: 0xFF1E6B4E,
    );

    await transaksi.simpan(
      tipe: TipeTransaksi.pemasukan,
      nominal: 300000,
      walletId: id,
      categoryId: await kategori(TipeTransaksi.pemasukan),
      terjadiPada: DateTime(2026, 3, 1),
    );
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 120000,
      walletId: id,
      categoryId: await kategori(TipeTransaksi.pengeluaran),
      terjadiPada: DateTime(2026, 3, 2),
    );
    await transaksi.simpanTransfer(
      dariWalletId: id,
      keWalletId: lain,
      nominal: 80000,
      terjadiPada: DateTime(2026, 3, 3),
    );
    await transaksi.simpanTransfer(
      dariWalletId: lain,
      keWalletId: id,
      nominal: 25000,
      terjadiPada: DateTime(2026, 3, 4),
    );
    await target.tambahDana(goalId: goalId, walletId: id, nominal: 60000);

    // 1.000.000 + 300.000 − 120.000 − 80.000 + 25.000 − 60.000
    expect(await saldo(id), 1065000);
    // 0 + 80.000 (transfer masuk) − 25.000 (transfer keluar)
    expect(await saldo(lain), 55000);
  });

  test('stream saldo ikut berubah saat transaksi ditambahkan', () async {
    final id = await dompetBaru('Tunai', saldoAwal: 10000);
    final nilai = <int>[];
    final langganan = db.watchSaldoSemua().listen(
      (baris) => nilai.add(baris.first.saldo),
    );

    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 2500,
      walletId: id,
      categoryId: await kategori(TipeTransaksi.pengeluaran),
      terjadiPada: DateTime(2026, 3, 10),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await langganan.cancel();

    expect(nilai.first, 10000);
    expect(nilai.last, 7500);
  });
}
