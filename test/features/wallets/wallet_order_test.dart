import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late WalletRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = WalletRepository(db);
  });

  tearDown(() => db.close());

  Future<String> create(String nama) => repo.save(
    nama: nama,
    tipe: WalletType.cash,
    saldoAwal: 10000,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  test('urutan kartu mengikuti simpanUrutan', () async {
    final a = await create('A');
    final b = await create('B');
    final c = await create('C');

    expect((await repo.watchActive().first).map((d) => d.nama), [
      'A',
      'B',
      'C',
    ]);

    await repo.saveOrder([c, a, b]);

    expect((await repo.watchActive().first).map((d) => d.nama), [
      'C',
      'A',
      'B',
    ]);
  });

  test('menyusun ulang tidak mengubah saldo dompet', () async {
    final a = await create('A');
    final b = await create('B');

    await repo.saveOrder([b, a]);

    final list = await repo.watchActive().first;
    expect(list.map((d) => d.nama), ['B', 'A']);
    expect(list.every((d) => d.saldoAwal == 10000), isTrue);
  });
}
