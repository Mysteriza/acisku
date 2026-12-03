import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late WalletRepository repo;

  setUp(() {
    db = AppDatabase.memori();
    repo = WalletRepository(db);
  });

  tearDown(() => db.close());

  Future<String> buat(String nama) => repo.simpan(
    nama: nama,
    tipe: TipeDompet.tunai,
    saldoAwal: 10000,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  test('urutan kartu mengikuti simpanUrutan', () async {
    final a = await buat('A');
    final b = await buat('B');
    final c = await buat('C');

    expect((await repo.watchAktif().first).map((d) => d.nama), ['A', 'B', 'C']);

    await repo.simpanUrutan([c, a, b]);

    expect((await repo.watchAktif().first).map((d) => d.nama), ['C', 'A', 'B']);
  });

  test('menyusun ulang tidak mengubah saldo dompet', () async {
    final a = await buat('A');
    final b = await buat('B');

    await repo.simpanUrutan([b, a]);

    final daftar = await repo.watchAktif().first;
    expect(daftar.map((d) => d.nama), ['B', 'A']);
    expect(daftar.every((d) => d.saldoAwal == 10000), isTrue);
  });
}
