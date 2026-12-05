import 'dart:convert';

import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/backup/backup_service.dart';
import 'package:acisku/core/backup/cadangan_kripto.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/settings/pengingat.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/features/goals/data/goal_repository.dart';
import 'package:acisku/features/transactions/data/transaction_repository.dart';
import 'package:acisku/features/wallets/data/wallet_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenUji implements PenyimpananToken {
  @override
  Future<String?> baca() async => 'token-uji';

  @override
  Future<void> tulis(String nilai) async {}

  @override
  Future<void> hapus() async {}
}

/// Token yang bisa diganti, untuk menguji pengembalian token lama.
class _TokenBerubah implements PenyimpananToken {
  _TokenBerubah([this.nilai]);

  String? nilai;

  @override
  Future<String?> baca() async => nilai;

  @override
  Future<void> tulis(String baru) async => nilai = baru;

  @override
  Future<void> hapus() async => nilai = null;
}

/// Kunci cadangan tetap untuk pengujian: cadangan selalu dikirim terenkripsi,
/// jadi setiap pemanggilan `cadangkan` wajib membawa kunci.
/// Bahan PIN perangkat yang dipakai menurunkan kunci cadangan di pengujian.
///
/// Salt-nya harus sama dengan `pinSalt` amplop, karena pemulihan hanya bisa
/// membuka amplop dengan kunci yang berasal dari hash PIN yang sama.
final _hashPinUji = List<int>.generate(32, (i) => i + 11);
final _saltPinUji = List<int>.generate(16, (i) => i + 1);
final _bahanUji = (hash: _hashPinUji, salt: _saltPinUji);

Future<KunciCadangan> kunciUji() =>
    KunciCadangan.dariHashPin(_hashPinUji, pinSalt: _saltPinUji);

/// Muatan yang sudah dibungkus amplop terenkripsi.
///
/// Pemulihan menolak muatan tanpa amplop, jadi pengujian pemulihan harus
/// menyajikan bentuk yang sama seperti yang dikirim aplikasi.
Future<Map<String, dynamic>> dalamAmplop(Map<String, Object?> isi) async =>
    bungkusCadangan(isi, await kunciUji());

/// Database SQLite asli (mode memori) plus klien server tiruan.
void main() {
  late AppDatabase db;
  late WalletRepository dompet;
  late TransactionRepository transaksi;

  setUp(() {
    db = AppDatabase.memori();
    dompet = WalletRepository(db);
    transaksi = TransactionRepository(db);
  });

  tearDown(() => db.close());

  BackupService layanan(http.Client klien) => BackupService(
    db,
    BackupRemote(
      urlServer: 'https://cadangan.test',
      klien: klien,
      penyimpanan: _TokenUji(),
    ),
    SettingsRepository(db),
  );

  BackupRemote remote(http.Client klien) => BackupRemote(
    urlServer: 'https://cadangan.test',
    klien: klien,
    penyimpanan: _TokenUji(),
  );

  Future<String> dompetBaru([String nama = 'Tunai']) => dompet.simpan(
    nama: nama,
    tipe: TipeDompet.tunai,
    saldoAwal: 0,
    ikon: 'wallet',
    warna: 0xFF1E6B4E,
  );

  Future<String> kategoriPertama(String tipe) async {
    final baris = await (db.select(
      db.categories,
    )..where((t) => t.tipe.equals(tipe))).get();
    return baris.first.id;
  }

  Map<String, Object?> barisTransaksi({
    required String id,
    required String walletId,
    required String categoryId,
    int nominal = 1000,
  }) => {
    'id': id,
    'tipe': TipeTransaksi.pengeluaran,
    'nominal': nominal,
    'wallet_id': walletId,
    'category_id': categoryId,
    'catatan': 'uji',
    'terjadi_pada': 1700000000000,
    'sumber': SumberTransaksi.manual,
    'dibuat_pada': 1700000000000,
    'diubah_pada': 1700000000000,
    'dihapus_pada': null,
  };

  Map<String, Object?> barisDompet(String id, [String nama = 'Dompet']) => {
    'id': id,
    'nama': nama,
    'tipe': TipeDompet.tunai,
    'saldo_awal': 0,
    'ikon': 'wallet',
    'warna': 0xFF1E6B4E,
    'urutan': 0,
    'diarsipkan': false,
    'dibuat_pada': 1700000000000,
    'diubah_pada': 1700000000000,
    'dihapus_pada': null,
  };

  test('muatan memuat versi skema dan daftar transaksi', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 25000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    final muatan = await layanan(
      MockClient((_) async => http.Response('{}', 200)),
    ).muatan();

    expect(muatan['schemaVersion'], versiSkemaCadangan);
    expect(muatan['transactions'], hasLength(1));
    expect(
      (muatan['transactions']! as List).first,
      containsPair('nominal', 25000),
    );
    expect(muatan['wallets'], isNotEmpty);
    expect(muatan['categories'], isNotEmpty);
  });

  test(
    'pulihkan mengganti transaksi dan dompet dalam satu transaksi',
    () async {
      final lama = await dompetBaru('Tunai');
      final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 5000,
        walletId: lama,
        categoryId: kategori,
        terjadiPada: DateTime.now(),
      );

      final jumlah =
          await layanan(MockClient((_) async => http.Response('{}', 200)))
              .pulihkan({
                'schemaVersion': 1,
                'wallets': [barisDompet('w-baru', 'Bank')],
                'categories': [
                  {
                    'id': kategori,
                    'nama': 'Lainnya',
                    'tipe': TipeTransaksi.pengeluaran,
                    'ikon': 'tag',
                    'warna': 0xFF1E6B4E,
                    'urutan': 0,
                    'bawaan': true,
                    'dibuat_pada': 1700000000000,
                    'diubah_pada': 1700000000000,
                    'dihapus_pada': null,
                  },
                ],
                'transactions': [
                  barisTransaksi(
                    id: 'tx-baru',
                    walletId: 'w-baru',
                    categoryId: kategori,
                    nominal: 99000,
                  ),
                ],
                'transfers': <Object?>[],
                'savingGoals': <Object?>[],
                'savingContributions': <Object?>[],
              });

      expect(jumlah, 1);

      final semua = await db.select(db.transactions).get();
      expect(semua, hasLength(1));
      expect(semua.single.id, 'tx-baru');
      expect(semua.single.walletId, 'w-baru');

      final semuaDompet = await db.select(db.wallets).get();
      expect(semuaDompet.map((d) => d.id), ['w-baru']);
    },
  );

  test('pulihkan gagal tidak mengubah data lokal', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 7000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    final service = layanan(MockClient((_) async => http.Response('{}', 200)));

    // Dompet 'w-hantu' tidak pernah dibuat, jadi insert transaksi melanggar
    // kunci asing dan seluruh penggantian harus dibatalkan.
    await expectLater(
      service.pulihkan({
        'schemaVersion': 1,
        'wallets': [barisDompet('w-hantu')],
        'transactions': [
          barisTransaksi(
            id: 'tx-hantu',
            walletId: 'w-hantu',
            categoryId: kategori,
          ),
        ],
      }),
      throwsA(anything),
    );

    final semua = await db.select(db.transactions).get();
    expect(semua, hasLength(1));
    expect(semua.single.nominal, 7000);
    expect(
      (await db.select(db.wallets).get()).any((d) => d.id == walletId),
      isTrue,
    );
  });

  group('cadangan tanpa amplop ditolak', () {
    // Penanda `format` ada di dalam muatan, jadi siapa pun yang menjawab
    // permintaan ke server bisa menghapusnya. Kehadiran atau ketiadaannya tidak
    // boleh dipakai untuk memutuskan percaya-tidaknya sebuah dokumen.
    test('pulihkanCadangan menolak dokumen tanpa amplop', () async {
      final walletId = await dompetBaru();
      final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 45000,
        walletId: walletId,
        categoryId: kategori,
        terjadiPada: DateTime.now(),
      );

      final polos = <String, Object?>{
        'schemaVersion': 2,
        'wallets': [barisDompet('w-palsu', 'Palsu')],
        'transactions': <Object?>[],
        'settings': {MetaKey.autoLockDetik: '180'},
      };

      final service = layanan(
        MockClient((permintaan) async {
          if (permintaan.url.path == '/backups') {
            return http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'palsu', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode(polos), 200);
        }),
      );

      final cadangan = (await service.cadanganTerbaru())!;
      await expectLater(
        service.pulihkanCadangan(cadangan, bahan: _bahanUji),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.pesan,
            'pesan',
            contains('tidak terenkripsi'),
          ),
        ),
      );

      // Data lokal tidak boleh tersentuh oleh dokumen yang ditolak.
      final semua = await db.select(db.transactions).get();
      expect(semua, hasLength(1));
      expect(semua.single.nominal, 45000);
      expect(await SettingsRepository(db).autoLockDetik(), 0);
    });

    test('perluPin menolak dokumen tanpa amplop sebelum PIN ditanya', () async {
      final service = layanan(
        MockClient(
          (_) async => http.Response(
            jsonEncode({'schemaVersion': 2, 'transactions': <Object?>[]}),
            200,
          ),
        ),
      );

      await expectLater(
        service.perluPin(
          const CadanganInfo(id: 'palsu', waktu: null, ukuran: 10),
          bahan: _bahanUji,
        ),
        throwsA(isA<RemoteBackupFailure>()),
      );
    });
  });

  test('muatan tanpa transactions ditolak dan data tetap', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 3000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    await expectLater(
      layanan(MockClient((_) async => http.Response('{}', 200)))
          .pulihkan({'schemaVersion': 1}),
      throwsA(isA<RemoteBackupFailure>()),
    );

    expect(await db.select(db.transactions).get(), hasLength(1));
  });

  test('pulihkanTerbaru memakai cadangan pertama dari /backups', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);

    // Kategori ikut dari database lokal supaya relasi transaksi tetap utuh.
    final dasar = await layanan(
      MockClient((_) async => http.Response('{}', 200)),
    ).muatan();
    final isi = <String, Object?>{
      ...dasar,
      'wallets': [barisDompet(walletId)],
      'transactions': [
        barisTransaksi(
          id: 'tx-server',
          walletId: walletId,
          categoryId: kategori,
        ),
      ],
    };

    final klien = MockClient((permintaan) async {
      if (permintaan.url.path == '/backups') {
        return http.Response(
          jsonEncode({
            'backups': [
              {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
              {'id': 'lama', 'time': '2026-10-24T10:00:00Z', 'bytes': 9},
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode(await dalamAmplop(isi)), 200);
    });

    final service = layanan(klien);
    final terbaru = await service.cadanganTerbaru();
    expect(terbaru, isNotNull);

    final hasil = await service.pulihkanCadangan(terbaru!, bahan: _bahanUji);

    expect(hasil.cadangan.id, 'baru');
    expect(hasil.jumlahTransaksi, 1);
    expect((await db.select(db.transactions).get()).single.id, 'tx-server');
  });

  group('sakelar Pengaturan ikut cadangan', () {
    /// Muatan cadangan yang dibuat dari database sekarang.
    Future<Map<String, Object?>> muatanSekarang() async =>
        layanan(MockClient((_) async => http.Response('{}', 200))).muatan();

    test('baca bank dan mode debugging ikut dikirim', () async {
      final repo = SettingsRepository(db);
      await repo.setBacaBankAktif(true);
      await repo.setDebugAktif(true);

      final pengaturan =
          (await muatanSekarang())['settings']! as Map<String, String>;

      expect(pengaturan[MetaKey.bacaBankAktif], '1');
      expect(pengaturan[MetaKey.debugAktif], '1');
    });

    test('pengingat buatan pengguna ikut kembali setelah pemulihan', () async {
      // Pengingat disimpan sebagai daftar di dalam satu nilai JSON; tanpa
      // pencadangan, pengguna harus menyusun ulang jam dan pesannya sendiri.
      final repo = SettingsRepository(db);
      await repo.setPengingatDaftar(const [
        Pengingat(id: 'a', jam: 7, menit: 15, pesan: 'Sarapan dulu, catat!'),
        Pengingat(id: 'b', jam: 21, menit: 0, pesan: 'Rekap belanja hari ini'),
      ]);

      final muatan = await muatanSekarang();
      final pengaturan = muatan['settings']! as Map<String, String>;
      expect(pengaturan[MetaKey.pengingatDaftar], isNotNull);

      // Pulihkan muatan itu ke database kosong.
      await layanan(
        MockClient((permintaan) async {
          if (permintaan.url.path == '/backups') {
            return http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode(await dalamAmplop(muatan)), 200);
        }),
      ).pulihkanCadangan(
        (await layanan(
          MockClient(
            (_) async => http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            ),
          ),
        ).cadanganTerbaru())!,
        bahan: _bahanUji,
      );

      final daftar = await SettingsRepository(db).pengingatDaftar();
      expect(daftar, hasLength(2));
      expect(daftar.first.jam, 7);
      expect(daftar.first.pesan, 'Sarapan dulu, catat!');
      expect(daftar.last.jam, 21);
    });

    test('pemulihan mengembalikan sakelar dari cadangan', () async {
      final walletId = await dompetBaru();
      final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);

      final isi = <String, Object?>{
        ...await muatanSekarang(),
        'wallets': [barisDompet(walletId)],
        'transactions': [
          barisTransaksi(
            id: 'tx-restore',
            walletId: walletId,
            categoryId: kategori,
          ),
        ],
        'settings': {
          MetaKey.tema: 'gelap',
          MetaKey.bacaBankAktif: '1',
          MetaKey.debugAktif: '1',
        },
      };

      final service = layanan(
        MockClient((permintaan) async {
          if (permintaan.url.path == '/backups') {
            return http.Response(
              jsonEncode({
                'backups': [
                  {'id': 'baru', 'time': '2026-10-25T10:00:00Z', 'bytes': 10},
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode(await dalamAmplop(isi)), 200);
        }),
      );

      await service.pulihkanCadangan(
        (await service.cadanganTerbaru())!,
        bahan: _bahanUji,
      );

      final repo = SettingsRepository(db);
      expect(await repo.bacaBankAktif(), isTrue);
      expect(await repo.debugAktif(), isTrue);
      expect(await repo.tema(), 'gelap');
    });

    test(
      'cadangan lama tanpa sakelar tidak mematikan setelan perangkat',
      () async {
        // Cadangan dari versi sebelum kedua sakelar dicadangkan: bagian
        // `settings` tidak memuat kuncinya, jadi nilai di perangkat bertahan.
        final repo = SettingsRepository(db);
        await repo.setBacaBankAktif(true);
        await repo.setDebugAktif(true);

        final walletId = await dompetBaru();
        final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
        final isi = <String, Object?>{
          ...await muatanSekarang(),
          'wallets': [barisDompet(walletId)],
          'transactions': [
            barisTransaksi(
              id: 'tx-lama',
              walletId: walletId,
              categoryId: kategori,
            ),
          ],
          'settings': {MetaKey.tema: 'terang'},
        };

        final service = layanan(
          MockClient((permintaan) async {
            if (permintaan.url.path == '/backups') {
              return http.Response(
                jsonEncode({
                  'backups': [
                    {'id': 'lama', 'time': '2026-10-24T10:00:00Z', 'bytes': 9},
                  ],
                }),
                200,
              );
            }
            return http.Response(jsonEncode(await dalamAmplop(isi)), 200);
          }),
        );

        await service.pulihkanCadangan(
          (await service.cadanganTerbaru())!,
          bahan: _bahanUji,
        );

        expect(await repo.tema(), 'terang');
        expect(await repo.bacaBankAktif(), isTrue);
        expect(await repo.debugAktif(), isTrue);
      },
    );
  });

  test('cadanganTerbaru kosong saat server belum punya backup', () async {
    final kosong = await layanan(
      MockClient((_) async => http.Response('{"backups":[]}', 200)),
    ).cadanganTerbaru();

    expect(kosong, isNull);
  });

  test('isi cadangan bertipe salah ditolak dengan pesan yang jelas', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 4500,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    // `id` bukan String. Dulu ini baru ketahuan dari kegagalan cast di tengah
    // penggantian isi; sekarang diperiksa lebih dulu sehingga pesannya
    // menyebut sebabnya dan data lokal tidak tersentuh sama sekali.
    await expectLater(
      layanan(MockClient((_) async => http.Response('{}', 200))).pulihkan({
        'schemaVersion': 1,
        'transactions': [
          {
            'id': 123,
            'tipe': TipeTransaksi.pengeluaran,
            'nominal': 1000,
            'wallet_id': walletId,
            'category_id': kategori,
            'terjadi_pada': 1700000000000,
            'dibuat_pada': 1700000000000,
            'diubah_pada': 1700000000000,
          },
        ],
      }),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.pesan,
          'pesan',
          allOf(contains('tidak sah'), contains('id')),
        ),
      ),
    );

    expect((await db.select(db.transactions).get()).single.nominal, 4500);
  });

  test('cadangan dari versi lebih baru ditolak', () async {
    await expectLater(
      layanan(
        MockClient((_) async => http.Response('{}', 200)),
      ).pulihkan({'schemaVersion': versiSkemaCadangan + 1, 'transactions': []}),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.pesan,
          'pesan',
          contains('versi lebih baru'),
        ),
      ),
    );
  });

  test('database kosong tidak mengirim cadangan kosong', () async {
    var kiriman = 0;
    final service = layanan(
      MockClient((_) async {
        kiriman += 1;
        return http.Response('{"ok":true}', 200);
      }),
    );

    final hasil = await service.cadangkan(kunci: await kunciUji());

    expect(hasil.status, StatusCadangan.tidakBerubah);
    expect(hasil.jumlahTransaksi, 0);
    expect(hasil.waktu, isNull);
    expect(kiriman, 0, reason: 'belum ada data, jangan buat cadangan kosong');
  });

  test('kiriman kedua dilewati bila isi tidak berubah', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 12000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    var kiriman = 0;
    final klien = MockClient((_) async {
      kiriman += 1;
      return http.Response('{"ok":true,"id":"b-1"}', 200);
    });
    final service = layanan(klien);

    final pertama = await service.cadangkan(kunci: await kunciUji());
    expect(pertama.status, StatusCadangan.terkirim);
    expect(pertama.jumlahTransaksi, 1);
    expect(kiriman, 1);
    expect(await service.terakhirDibackup(), isNotNull);

    final kedua = await service.cadangkan(kunci: await kunciUji());
    expect(kedua.status, StatusCadangan.tidakBerubah);
    expect(kiriman, 1, reason: 'isi sama, tidak boleh dikirim ulang');

    await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 30000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    final ketiga = await service.cadangkan(kunci: await kunciUji());
    expect(ketiga.status, StatusCadangan.terkirim);
    expect(ketiga.jumlahTransaksi, 2);
    expect(kiriman, 2);
  });

  test('penghapusan transaksi juga terdeteksi sebagai perubahan', () async {
    final walletId = await dompetBaru();
    final kategori = await kategoriPertama(TipeTransaksi.pengeluaran);
    final id = await transaksi.simpan(
      tipe: TipeTransaksi.pengeluaran,
      nominal: 8000,
      walletId: walletId,
      categoryId: kategori,
      terjadiPada: DateTime.now(),
    );

    var kiriman = 0;
    final service = layanan(
      MockClient((_) async {
        kiriman += 1;
        return http.Response('{"ok":true}', 200);
      }),
    );

    expect(
      (await service.cadangkan(kunci: await kunciUji())).status,
      StatusCadangan.terkirim,
    );
    await transaksi.hapus(id);
    expect(
      (await service.cadangkan(kunci: await kunciUji())).status,
      StatusCadangan.terkirim,
    );
    expect(kiriman, 2);
  });

  test('token ditolak dikembalikan ke token lama', () async {
    final penyimpanan = _TokenBerubah('token-lama');
    final service = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: MockClient((_) async => http.Response('no', 401)),
        penyimpanan: penyimpanan,
      ),
      SettingsRepository(db),
    );

    await expectLater(
      service.simpanTokenTerverifikasi('token-baru'),
      throwsA(isA<RemoteBackupFailure>()),
    );
    expect(penyimpanan.nilai, 'token-lama');
  });

  test('token yang diterima server tersimpan', () async {
    final penyimpanan = _TokenBerubah();
    final service = BackupService(
      db,
      BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: MockClient((_) async => http.Response('{"backups":[]}', 200)),
        penyimpanan: penyimpanan,
      ),
      SettingsRepository(db),
    );

    await service.simpanTokenTerverifikasi('  token-baru  ');

    expect(penyimpanan.nilai, 'token-baru');
  });

  test('remote.punyaToken membaca penyimpanan aman', () async {
    final klien = MockClient((_) async => http.Response('{}', 200));
    expect(await remote(klien).punyaToken(), isTrue);
  });

  test(
    'preferensi ikut dicadangkan tanpa rahasia dan pembukuan lokal',
    () async {
      final pengaturan = SettingsRepository(db);
      await pengaturan.setTema('gelap');
      await pengaturan.setAutoLockDetik(60);
      await pengaturan.setOnboardingSelesai(true);
      await pengaturan.setIzinDiminta(true);
      await pengaturan.setSidikCadangan('sidik-lama');

      final muatan = await layanan(
        MockClient((_) async => http.Response('{}', 200)),
      ).muatan();

      final settings = muatan['settings']! as Map<String, String>;
      expect(settings['tema'], 'gelap');
      expect(settings['auto_lock_detik'], '60');

      // Pembukuan perangkat tidak boleh ikut: perangkat baru yang memulihkannya
      // akan melewati onboarding padahal PIN belum pernah dibuat.
      expect(settings.containsKey(MetaKey.onboardingSelesai), isFalse);
      expect(settings.containsKey(MetaKey.izinDiminta), isFalse);
      expect(settings.containsKey(MetaKey.sidikCadangan), isFalse);

      // Tidak ada nilai rahasia yang bocor ke muatan.
      final teks = jsonEncode(muatan);
      expect(teks, isNot(contains('token-uji')));
      expect(teks.toLowerCase(), isNot(contains('api')));
    },
  );

  test('pemulihan menerapkan preferensi dari cadangan', () async {
    final pengaturan = SettingsRepository(db);
    await pengaturan.setTema('terang');

    await layanan(MockClient((_) async => http.Response('{}', 200))).pulihkan({
      'schemaVersion': versiSkemaCadangan,
      'transactions': <Object?>[],
      'settings': {'tema': 'gelap', 'auto_lock_detik': '120'},
    });

    expect(await pengaturan.tema(), 'gelap');
    expect(await pengaturan.autoLockDetik(), 120);
  });

  test('cadangan versi 1 tanpa settings tetap bisa dipulihkan', () async {
    final pengaturan = SettingsRepository(db);
    await pengaturan.setTema('terang');

    await layanan(MockClient((_) async => http.Response('{}', 200)))
        .pulihkan({'schemaVersion': 1, 'transactions': <Object?>[]});

    // Tidak ada bagian settings: preferensi lokal dibiarkan apa adanya.
    expect(await pengaturan.tema(), 'terang');
  });

  group('kegagalan permanen', () {
    /// Server yang menolak setiap permintaan dengan kode tertentu.
    MockClient tolak(int status) =>
        MockClient((_) async => http.Response('{}', status));

    /// Satu transaksi supaya isi database dianggap layak dicadangkan.
    /// Tanpa ini `cadangkan` melewati pengiriman (database kosong).
    Future<void> adaTransaksi() async {
      final walletId = await dompetBaru();
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 1000,
        walletId: walletId,
        categoryId: await kategoriPertama(TipeTransaksi.pengeluaran),
        terjadiPada: DateTime(2026, 3, 10),
      );
    }

    test('token ditolak dicatat supaya terlihat di Pengaturan', () async {
      final pengaturan = SettingsRepository(db);
      await adaTransaksi();

      await expectLater(
        layanan(tolak(401)).cadangkan(kunci: await kunciUji()),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.permanen,
            'permanen',
            true,
          ),
        ),
      );

      final gagal = await pengaturan.backupGagal();
      expect(gagal, isNotNull);
      expect(gagal!.pesan, contains('Token'));
    });

    test('jaringan sesaat tidak dicatat', () async {
      final pengaturan = SettingsRepository(db);
      await adaTransaksi();

      await expectLater(
        layanan(tolak(500)).cadangkan(kunci: await kunciUji()),
        throwsA(isA<RemoteBackupFailure>()),
      );

      expect(
        await pengaturan.backupGagal(),
        isNull,
        reason: 'server bermasalah sesaat bukan urusan pengguna',
      );
    });

    test('cadangan yang berhasil menghapus catatan lama', () async {
      final pengaturan = SettingsRepository(db);
      await adaTransaksi();
      await pengaturan.setBackupGagal(
        'Token cadangan salah atau tidak berlaku.',
      );

      await layanan(MockClient((_) async => http.Response('{}', 200)))
          .cadangkan(kunci: await kunciUji());

      expect(await pengaturan.backupGagal(), isNull);
    });
  });

  group('pratinjau pemulihan', () {
    test('menghitung isi tanpa menyentuh data lokal', () async {
      await dompetBaru('Tunai');
      await dompetBaru('Jago');
      await transaksi.simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 25000,
        walletId: (await db.select(db.wallets).get()).first.id,
        categoryId: await kategoriPertama(TipeTransaksi.pengeluaran),
        terjadiPada: DateTime(2026, 3, 10),
      );
      final sebelum = (await db.select(db.transactions).get()).length;

      final isi = {
        'schemaVersion': versiSkemaCadangan,
        'transactions': <Object?>[
          {'id': 'x1'},
          {'id': 'x2'},
        ],
        'wallets': <Object?>[
          {'id': 'w1'},
        ],
        'categories': <Object?>[
          {'id': 'k1'},
        ],
        'savingGoals': <Object?>[],
      };
      final amplop = await dalamAmplop(isi);

      final layananUji = layanan(
        MockClient((_) async => http.Response(jsonEncode(amplop), 200)),
      );
      final pratinjau = await layananUji.bukaPratinjau(
        const CadanganInfo(id: 'c1'),
        pin: '123456',
        bahan: _bahanUji,
      );

      expect(pratinjau.jumlahTransaksi, 2);
      expect(pratinjau.jumlahDompet, 1);
      expect(pratinjau.jumlahKategori, 1);
      expect(pratinjau.jumlahTarget, 0);
      expect(
        (await db.select(db.transactions).get()).length,
        sebelum,
        reason: 'pratinjau tidak boleh menulis apa pun',
      );
    });

    test('menerapkan pratinjau mengganti isi database', () async {
      await dompetBaru('Tunai');
      final isi = {
        'schemaVersion': versiSkemaCadangan,
        'transactions': <Object?>[],
        'wallets': <Object?>[],
        'categories': <Object?>[],
        'savingGoals': <Object?>[],
        'savingContributions': <Object?>[],
        'transfers': <Object?>[],
      };
      final amplop = await dalamAmplop(isi);
      final layananUji = layanan(
        MockClient((_) async => http.Response(jsonEncode(amplop), 200)),
      );

      final pratinjau = await layananUji.bukaPratinjau(
        const CadanganInfo(id: 'c1'),
        pin: '123456',
        bahan: _bahanUji,
      );
      await layananUji.terapkanPratinjau(pratinjau);

      expect(await db.select(db.wallets).get(), isEmpty);
    });
    test('muatan lokal bisa dipakai untuk membatalkan pemulihan', () async {
      await dompetBaru('Tunai');
      final layananUji = layanan(
        MockClient((_) async => http.Response('{}', 200)),
      );
      final sebelum = await layananUji.muatan();

      // Pemulihan mengosongkan dompet...
      await layananUji.pulihkan({
        'schemaVersion': versiSkemaCadangan,
        'transactions': <Object?>[],
        'wallets': <Object?>[],
        'categories': <Object?>[],
        'savingGoals': <Object?>[],
        'savingContributions': <Object?>[],
        'transfers': <Object?>[],
      });
      expect(await db.select(db.wallets).get(), isEmpty);

      // ...lalu salinan di memori mengembalikannya.
      await layananUji.pulihkan(sebelum);
      expect(await db.select(db.wallets).get(), hasLength(1));
    });
  });

  group('validasi isi cadangan', () {
    MockClient biasa() => MockClient((_) async => http.Response('{}', 200));

    /// Muatan lengkap minimal: satu dompet, dua kategori, transaksi sah.
    Map<String, Object?> muatan({
      Map<String, Object?>? transaksi,
      Map<String, Object?>? transfer,
      Map<String, Object?>? target,
      List<Object?>? dompet,
    }) => {
      'schemaVersion': versiSkemaCadangan,
      'wallets':
          dompet ??
          [
            {
              'id': 'w1',
              'nama': 'Tunai',
              'tipe': TipeDompet.tunai,
              'saldo_awal': 0,
              'ikon': 'wallet',
              'warna': 1,
              'urutan': 0,
              'diarsipkan': false,
              'dibuat_pada': 1,
              'diubah_pada': 1,
              'dihapus_pada': null,
            },
          ],
      'categories': [
        {
          'id': 'k1',
          'nama': 'Makan',
          'tipe': TipeTransaksi.pengeluaran,
          'ikon': 'label',
          'warna': 1,
          'urutan': 0,
          'bawaan': false,
          'dibuat_pada': 1,
          'diubah_pada': 1,
          'dihapus_pada': null,
        },
      ],
      'transactions': [
        transaksi ??
            {
              'id': 't1',
              'tipe': TipeTransaksi.pengeluaran,
              'nominal': 1000,
              'wallet_id': 'w1',
              'category_id': 'k1',
              'catatan': null,
              'terjadi_pada': 1,
              'sumber': SumberTransaksi.manual,
              'dibuat_pada': 1,
              'diubah_pada': 1,
              'dihapus_pada': null,
            },
      ],
      'transfers': [?transfer],
      'savingGoals': [?target],
      'savingContributions': <Object?>[],
      'settings': <String, String>{},
    };

    Future<void> tolak(Map<String, Object?> isi, String sebab) async {
      // Data lokal disiapkan lebih dulu, lalu dipastikan tidak berubah.
      await dompetBaru('Tunai');
      final sebelum = (await db.select(db.wallets).get()).length;

      await expectLater(
        layanan(biasa()).pulihkan(isi as Map<String, dynamic>),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.pesan,
            'pesan',
            allOf(contains('tidak sah'), contains(sebab)),
          ),
        ),
      );

      expect(
        (await db.select(db.wallets).get()).length,
        sebelum,
        reason: 'penolakan tidak boleh menyentuh data lokal',
      );
    }

    test('nominal nol ditolak', () async {
      await tolak(
        muatan(
          transaksi: {
            'id': 't1',
            'tipe': TipeTransaksi.pengeluaran,
            'nominal': 0,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
          },
        ),
        'nominal',
      );
    });

    test('nominal negatif ditolak', () async {
      await tolak(
        muatan(
          transaksi: {
            'id': 't1',
            'tipe': TipeTransaksi.pengeluaran,
            'nominal': -500,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
          },
        ),
        'nominal',
      );
    });

    test('jenis transaksi asing ditolak', () async {
      await tolak(
        muatan(
          transaksi: {
            'id': 't1',
            'tipe': 'transfer',
            'nominal': 1000,
            'wallet_id': 'w1',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
          },
        ),
        'jenis',
      );
    });

    test('transaksi menunjuk dompet yang tidak ada ditolak', () async {
      await tolak(
        muatan(
          transaksi: {
            'id': 't1',
            'tipe': TipeTransaksi.pengeluaran,
            'nominal': 1000,
            'wallet_id': 'tidak-ada',
            'category_id': 'k1',
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
          },
        ),
        'dompet',
      );
    });

    test('jenis kategori yang tidak cocok ditolak', () async {
      // Kategori pemasukan dipakai untuk transaksi pengeluaran: laporan
      // kategori akan memasukkan nominal ke kolom yang salah.
      final isi = muatan(
        transaksi: {
          'id': 't1',
          'tipe': TipeTransaksi.pemasukan,
          'nominal': 1000,
          'wallet_id': 'w1',
          'category_id': 'k1',
          'terjadi_pada': 1,
          'dibuat_pada': 1,
          'diubah_pada': 1,
        },
      );
      await tolak(isi, 'kategori');
    });

    test('transfer ke dompet yang sama ditolak', () async {
      await tolak(
        muatan(
          transfer: {
            'id': 'tr1',
            'dari_wallet_id': 'w1',
            'ke_wallet_id': 'w1',
            'nominal': 1000,
            'catatan': null,
            'terjadi_pada': 1,
            'dibuat_pada': 1,
            'diubah_pada': 1,
            'dihapus_pada': null,
          },
        ),
        'dompet yang sama',
      );
    });

    test('target tabungan bernilai nol ditolak', () async {
      await tolak(
        muatan(
          target: {
            'id': 'g1',
            'nama': 'Liburan',
            'target_nominal': 0,
            'tenggat': null,
            'ikon': 'savings',
            'warna': 1,
            'tercapai_pada': null,
            'dibuat_pada': 1,
            'diubah_pada': 1,
            'dihapus_pada': null,
          },
        ),
        'target',
      );
    });

    test('muatan yang sah tetap bisa dipulihkan', () async {
      await layanan(biasa()).pulihkan(muatan() as Map<String, dynamic>);

      expect(await db.select(db.wallets).get(), hasLength(1));
      expect(await db.select(db.transactions).get(), hasLength(1));
    });

    test('transaksi bersumber tabungan ikut tersimpan dan pulih', () async {
      // Sumber dana tabungan harus bertahan melewati cadangan: kalau `goal_id`
      // hilang, pengeluaran itu berubah menjadi tanpa sumber dan ditolak saat
      // dipulihkan (atau lebih buruk, memotong dompet yang salah).
      final goalId = await GoalRepository(db).simpan(
        nama: 'Liburan',
        targetNominal: 500000,
        ikon: 'savings',
        warna: 1,
      );
      // Dana harus ada lebih dulu: pengeluaran dari tabungan tidak boleh
      // melebihi dana yang terkumpul.
      await GoalRepository(db).tambahDana(goalId: goalId, nominal: 100000);
      await TransactionRepository(db).simpan(
        tipe: TipeTransaksi.pengeluaran,
        nominal: 25000,
        goalId: goalId,
        categoryId: await kategoriPertama(TipeTransaksi.pengeluaran),
        terjadiPada: DateTime(2026, 3, 10),
      );

      final service = layanan(biasa());
      final isi = await service.muatan();
      final baris = (isi['transactions']! as List).single as Map;
      expect(baris['goal_id'], goalId);
      expect(baris['wallet_id'], isNull);

      // Pulihkan ke database yang sudah dikosongkan: sumber tabungan tetap ada.
      await db.hapusSeluruhData();
      await service.pulihkan(isi);

      final pulih = (await db.select(db.transactions).get()).single;
      expect(pulih.goalId, goalId);
      expect(pulih.walletId, isNull);
    });

    test('cadangan dengan dua sumber dana ditolak', () async {
      final isi = muatan(
        transaksi: {
          'id': 't1',
          'tipe': TipeTransaksi.pengeluaran,
          'nominal': 1000,
          'wallet_id': 'w1',
          'goal_id': 'g1',
          'category_id': 'k1',
          'terjadi_pada': 1,
          'dibuat_pada': 1,
          'diubah_pada': 1,
        },
      );
      await tolak(isi, 'sumber dana');
    });
  });
}
