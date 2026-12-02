import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/seed.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/penyesuaian_saldo.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

/// Menyetel saldo dompet harus meninggalkan jejak: selisihnya dicatat sebagai
/// transaksi penyesuaian, dan saldo yang dihitung sesudahnya sama dengan angka
/// yang diketik pengguna.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late PenyesuaianSaldo penyimpan;
  late String walletId;

  setUp(() async {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    penyimpan = PenyesuaianSaldo(db);
    walletId = await dompet.simpan(
      nama: 'Jago',
      tipe: TipeDompet.bank,
      saldoAwal: 100000,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
  });

  tearDown(() => db.close());

  Future<int> saldo() => db.saldoWallet(walletId);

  Future<List<Transaksi>> semuaTransaksi() => (db.select(
    db.transactions,
  )..where((t) => t.walletId.equals(walletId) & t.dihapusPada.isNull())).get();

  Future<void> setel(int saldoBaru) async {
    await penyimpan.simpan(
      id: walletId,
      nama: 'Jago',
      tipe: TipeDompet.bank,
      saldoTujuan: saldoBaru,
      ikon: 'wallet',
      warna: 0xFF1E6B4E,
    );
  }

  test('saldo naik dicatat sebagai pemasukan bertanda plus', () async {
    await setel(125000);

    expect(await saldo(), 125000);

    final baris = await semuaTransaksi();
    expect(baris, hasLength(1));
    expect(baris.single.tipe, TipeTransaksi.pemasukan);
    expect(baris.single.nominal, 25000);
    expect(baris.single.catatan, 'dari Rp100.000');
    expect(baris.single.sumber, SumberTransaksi.penyesuaian);
  });

  test(
    'penyesuaian tidak dihitung sebagai pemasukan atau pengeluaran',
    () async {
      await setel(125000);

      final ringkasan = await db.watchRingkasanHari(DateTime.now()).first;
      expect(ringkasan.masuk, 0);
      expect(ringkasan.keluar, 0);
      expect(await saldo(), 125000);
    },
  );

  test('saldo turun dicatat sebagai pengeluaran bertanda minus', () async {
    await setel(60000);

    expect(await saldo(), 60000);

    final baris = await semuaTransaksi();
    expect(baris, hasLength(1));
    expect(baris.single.tipe, TipeTransaksi.pengeluaran);
    expect(baris.single.nominal, 40000);
    expect(baris.single.catatan, 'dari Rp100.000');
  });

  test('saldo tidak berubah tidak membuat transaksi', () async {
    await setel(100000);

    expect(await saldo(), 100000);
    expect(await semuaTransaksi(), isEmpty);
  });

  test('saldo awal tidak ikut digeser oleh penyesuaian', () async {
    // Kalau saldo awal ikut bergeser dan transaksi juga dicatat, saldonya akan
    // terhitung dua kali.
    await setel(125000);
    expect((await dompet.cari(walletId))!.saldoAwal, 100000);
    expect(await saldo(), 125000);

    await setel(90000);
    expect((await dompet.cari(walletId))!.saldoAwal, 100000);
    expect(await saldo(), 90000);

    // Dua penyesuaian, dua transaksi, saldo akhir sesuai angka terakhir.
    final baris = await semuaTransaksi();
    expect(baris, hasLength(2));
    // Catatan tiap penyesuaian menyebut saldo tepat sebelum penyesuaian itu,
    // bukan saldo awal dompet.
    final catatan = baris.map((t) => t.catatan).toSet();
    expect(catatan, {'dari Rp100.000', 'dari Rp125.000'});
  });

  test('penyesuaian memakai kategori Update Saldo sesuai arah', () async {
    await setel(150000);
    await setel(100000);

    final kategori = {
      for (final k in await db.select(db.categories).get()) k.id: k,
    };
    final baris = await semuaTransaksi();
    expect(baris, hasLength(2));
    for (final t in baris) {
      final k = kategori[t.categoryId]!;
      expect(k.nama, kategoriUpdateSaldo);
      expect(k.tipe, t.tipe, reason: 'kategori harus sejenis transaksinya');
    }
  });

  test('jatuh ke Lainnya bila Update Saldo dihapus pengguna', () async {
    // Kategori bawaan boleh dihapus; penyesuaian tetap harus tercatat dan
    // memakai kategori lain yang sejenis, bukan menggeser saldo awal diam-diam.
    await (db.delete(
      db.categories,
    )..where((t) => t.nama.equals(kategoriUpdateSaldo))).go();

    await setel(125000);

    expect(await saldo(), 125000);
    final baris = await semuaTransaksi();
    expect(baris, hasLength(1));
    final kategori = await (db.select(
      db.categories,
    )..where((t) => t.id.equals(baris.single.categoryId))).getSingle();
    expect(kategori.nama, 'Lainnya');
  });

  test('saldo tetap tepat walau ada transaksi lain sebelum disimpan', () async {
    // Skenario nyata: lembar dompet dibuka saat saldo 100.000, pengguna mengetik
    // 120.000, lalu notifikasi bank mencatat pengeluaran 5.000 sebelum Simpan.
    // Selisih harus dihitung dari saldo 95.000, bukan dari 100.000 yang sudah
    // basi — kalau tidak, saldo berhenti di 115.000.
    await TransactionRepository(db).simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 5000,
      walletId: walletId,
      categoryId:
          (await (db.select(db.categories)
                    ..where((c) => c.tipe.equals(TipeTransaksi.pengeluaran))
                    ..limit(1))
                  .get())
              .single
              .id,
      terjadiPada: DateTime(2026, 3, 10),
    );
    expect(await saldo(), 95000);

    await setel(120000);

    expect(await saldo(), 120000, reason: 'harus tepat seperti yang diketik');
    final penyesuaian = (await semuaTransaksi())
        .where((t) => t.catatan?.startsWith('dari ') ?? false)
        .toList();
    expect(penyesuaian, hasLength(1));
    expect(penyesuaian.single.nominal, 25000);
    expect(penyesuaian.single.catatan, 'dari Rp95.000');
  });

  test('gagal di tengah tidak meninggalkan transaksi setengah jadi', () async {
    // Id dompet yang tidak ada membuat insert transaksi penyesuaian melanggar
    // kunci asing. Karena dompet dan transaksi ditulis dalam satu transaksi
    // database, tidak boleh ada baris uang yang tersisa.
    await expectLater(
      penyimpan.simpan(
        id: 'dompet-tidak-ada',
        nama: 'Hantu',
        tipe: TipeDompet.bank,
        saldoTujuan: 25000,
        ikon: 'wallet',
        warna: 0xFF1E6B4E,
      ),
      throwsA(anything),
    );

    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await db.select(db.wallets).get(), hasLength(1));
  });
}
