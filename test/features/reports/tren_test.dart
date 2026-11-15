import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/reports/data/report_repository.dart';
import 'package:acisku/features/reports/domain/periode.dart';
import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:flutter_test/flutter_test.dart';

/// Tren dihitung SQL, bukan dengan memindahkan setiap baris ke Dart. Yang
/// diuji di sini: batas hari tetap memakai zona waktu perangkat, dan seluruh
/// sumber dana ikut terhitung.
void main() {
  late AppDatabase db;
  late ReportRepository repo;

  setUp(() async {
    db = AppDatabase.memori();
    repo = ReportRepository(db);
    final cap = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            id: 'w1',
            nama: 'Tunai',
            dibuatPada: cap,
            diubahPada: cap,
          ),
        );
    for (final (id, nama, tipe) in [
      ('k1', 'Makan', TipeTransaksi.pengeluaran),
      ('k2', 'Gaji', TipeTransaksi.pemasukan),
    ]) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: id,
              nama: nama,
              tipe: tipe,
              ikon: 'label',
              warna: 0xFF1E6B4E,
              dibuatPada: cap,
              diubahPada: cap,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  });

  tearDown(() => db.close());

  Future<void> catat(int nominal, DateTime waktu, {bool masuk = false}) async {
    final cap = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 't${waktu.microsecondsSinceEpoch}$nominal',
            tipe: masuk ? TipeTransaksi.pemasukan : TipeTransaksi.pengeluaran,
            nominal: nominal,
            walletId: Value('w1'),
            categoryId: masuk ? 'k2' : 'k1',
            terjadiPada: waktu.millisecondsSinceEpoch,
            dibuatPada: cap,
            diubahPada: cap,
          ),
        );
  }

  test('transaksi pukul 23.59 dan 00.01 masuk hari yang berbeda', () async {
    final awal = DateTime(2026, 3, 1);
    final akhir = DateTime(2026, 3, 31, 23, 59, 59, 999);
    await catat(10000, DateTime(2026, 3, 10, 23, 59));
    await catat(20000, DateTime(2026, 3, 11, 0, 1));

    final tren = await repo.hitung(
      rentang: RentangPeriode(awal: awal, akhir: akhir),
    );

    expect(tren.tren.length, 2, reason: 'dua hari lokal, bukan satu');
    expect(tren.tren[0].tanggal, DateTime(2026, 3, 10));
    expect(tren.tren[0].keluar, 10000);
    expect(tren.tren[1].tanggal, DateTime(2026, 3, 11));
    expect(tren.tren[1].keluar, 20000);
  });

  test('beberapa transaksi pada hari yang sama dijumlahkan', () async {
    await catat(15000, DateTime(2026, 3, 10, 8));
    await catat(25000, DateTime(2026, 3, 10, 19));
    await catat(40000, DateTime(2026, 3, 10, 20), masuk: true);

    final tren = await repo.hitung(
      rentang: RentangPeriode(
        awal: DateTime(2026, 3, 1),
        akhir: DateTime(2026, 3, 31, 23, 59, 59, 999),
      ),
    );

    expect(tren.tren.length, 1);
    expect(tren.tren.single.keluar, 40000);
    expect(tren.tren.single.masuk, 40000);
  });

  test('rentang panjang dikelompokkan per bulan', () async {
    await catat(10000, DateTime(2026, 1, 5));
    await catat(20000, DateTime(2026, 1, 25));
    await catat(30000, DateTime(2026, 2, 8));

    final tren = await repo.hitung(
      rentang: RentangPeriode(
        awal: DateTime(2026, 1, 1),
        akhir: DateTime(2026, 2, 28, 23, 59, 59, 999),
      ),
    );

    expect(tren.tren.length, 2);
    expect(tren.tren[0].bulanan, isTrue);
    expect(tren.tren[0].tanggal, DateTime(2026, 1));
    expect(tren.tren[0].keluar, 30000);
    expect(tren.tren[1].tanggal, DateTime(2026, 2));
    expect(tren.tren[1].keluar, 30000);
  });

  test('transaksi terhapus tidak ikut dihitung', () async {
    await catat(10000, DateTime(2026, 3, 10, 9));
    await db.update(db.transactions).write(
      const TransactionsCompanion(dihapusPada: Value(1)),
    );

    final tren = await repo.hitung(
      rentang: RentangPeriode(
        awal: DateTime(2026, 3, 1),
        akhir: DateTime(2026, 3, 31, 23, 59, 59, 999),
      ),
    );

    expect(tren.tren, isEmpty);
  });
}
