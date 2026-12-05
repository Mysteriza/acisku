import 'dart:convert';

import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenPalsu implements PenyimpananToken {
  _TokenPalsu([this.nilai]);

  String? nilai;
  int tulisan = 0;

  @override
  Future<String?> baca() async => nilai;

  @override
  Future<void> tulis(String nilaiBaru) async {
    tulisan += 1;
    nilai = nilaiBaru;
  }

  @override
  Future<void> hapus() async {
    nilai = null;
  }
}

class _TokenRusak implements PenyimpananToken {
  @override
  Future<String?> baca() async => throw StateError('keystore mati');

  @override
  Future<void> tulis(String nilai) async => throw StateError('keystore mati');

  @override
  Future<void> hapus() async => throw StateError('keystore mati');
}

void main() {
  final muatan = <String, Object?>{
    'schemaVersion': 1,
    'transactions': [
      {'id': 'tx-1', 'tipe': 'pengeluaran', 'nominal': 25000},
    ],
  };

  BackupRemote klien(http.Client handal, {String? token = 'token-uji'}) =>
      BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: handal,
        penyimpanan: _TokenPalsu(token),
      );

  test('balasan pengiriman dibaca sebentar lalu dihentikan', () async {
    final panjang = _KlienBalasanPanjang();
    final remote = klien(panjang);

    await remote.kirim(muatan);

    // Dua potongan 32 KiB cukup untuk melewati batas 64 KiB. Kalau badan
    // ditampung utuh, klien akan menarik potongan ketiga dan melempar galat.
    expect(
      panjang.dibaca,
      lessThanOrEqualTo(_KlienBalasanPanjang.maksPotongan),
    );
  });

  test('mengirim muatan ke /backup dengan header Bearer', () async {
    late http.Request tertangkap;
    final remote = klien(
      MockClient((permintaan) async {
        tertangkap = permintaan;
        return http.Response('{"ok":true,"id":"b-1"}', 200);
      }),
    );

    await remote.kirim(muatan);

    expect(tertangkap.method, 'POST');
    expect(tertangkap.url.toString(), 'https://cadangan.test/backup');
    expect(tertangkap.headers['Authorization'], 'Bearer token-uji');
    expect(tertangkap.headers['Content-Type'], startsWith('application/json'));

    final badan = jsonDecode(tertangkap.body) as Map<String, Object?>;
    expect(badan['schemaVersion'], 1);
    final terkirim = (badan['transactions']! as List).single;
    expect(terkirim, (muatan['transactions']! as List).single);
  });

  test('tanpa token tidak ada permintaan sama sekali', () async {
    var dipanggil = 0;
    final remote = klien(
      MockClient((_) async {
        dipanggil += 1;
        return http.Response('{"ok":true}', 200);
      }),
      token: null,
    );

    await expectLater(
      remote.kirim(muatan),
      throwsA(isA<RemoteBackupFailure>()),
    );
    expect(dipanggil, 0);
    expect(await remote.punyaToken(), isFalse);
  });

  test('token ditolak memberi pesan token salah', () async {
    final remote = klien(
      MockClient((_) async => http.Response('{"ok":false}', 401)),
    );

    await expectLater(
      remote.kirim(muatan),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.pesan,
          'pesan',
          contains('Token'),
        ),
      ),
    );
  });

  test('jaringan gagal memberi pesan koneksi, bukan kode HTTP', () async {
    final remote = klien(
      MockClient((_) async => throw http.ClientException('putus')),
    );

    await expectLater(
      remote.kirim(muatan),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.pesan,
          'pesan',
          contains('koneksi'),
        ),
      ),
    );
  });

  test('daftar membaca id, waktu, dan ukuran', () async {
    final remote = klien(
      MockClient(
        (permintaan) async => http.Response(
          jsonEncode({
            'backups': [
              {'id': 'b-2', 'time': '2026-10-25T10:00:00Z', 'bytes': 1200},
              {'id': 'b-1', 'time': '2026-10-24T10:00:00Z', 'bytes': 900},
            ],
          }),
          200,
        ),
      ),
    );

    final daftar = await remote.daftar();

    expect(daftar.map((e) => e.id), ['b-2', 'b-1']);
    expect(daftar.first.ukuran, 1200);
    expect(daftar.first.waktu?.toUtc(), DateTime.utc(2026, 10, 25, 10));
  });

  test('daftar kosong dikembalikan sebagai list kosong', () async {
    final remote = klien(
      MockClient((_) async => http.Response('{"backups":[]}', 200)),
    );

    expect(await remote.daftar(), isEmpty);
  });

  test('ambil mengembalikan isi cadangan apa adanya', () async {
    late Uri alamat;
    final remote = klien(
      MockClient((permintaan) async {
        alamat = permintaan.url;
        return http.Response('{"schemaVersion":1,"transactions":[]}', 200);
      }),
    );

    final isi = await remote.ambil('b 1');

    expect(alamat.toString(), 'https://cadangan.test/backup/b%201');
    expect(isi['schemaVersion'], 1);
  });

  test('penyimpanan aman rusak tidak membuat aplikasi gagal', () async {
    final cadangan = BackupRemote(
      urlServer: 'https://cadangan.test',
      klien: MockClient((_) async => http.Response('{"ok":true}', 200)),
      penyimpanan: _TokenRusak(),
    );

    expect(await cadangan.punyaToken(), isFalse);
    await expectLater(
      cadangan.kirim(muatan),
      throwsA(isA<RemoteBackupFailure>()),
    );
  });

  test('token bisa disimpan dan dihapus dari aplikasi', () async {
    final penyimpanan = _TokenPalsu();
    final remote = BackupRemote(
      urlServer: 'https://cadangan.test',
      klien: MockClient((_) async => http.Response('{"ok":true}', 200)),
      penyimpanan: penyimpanan,
    );

    await remote.simpanToken('  token-baru  ');
    expect(penyimpanan.nilai, 'token-baru');
    expect(await remote.punyaToken(), isTrue);

    await remote.hapusToken();
    expect(penyimpanan.nilai, isNull);
    expect(await remote.punyaToken(), isFalse);
  });

  test('siapkanToken tidak menulis apa pun tanpa token dari build', () async {
    final penyimpanan = _TokenPalsu();
    final remote = BackupRemote(
      urlServer: 'https://cadangan.test',
      klien: MockClient((_) async => http.Response('{"ok":true}', 200)),
      penyimpanan: penyimpanan,
    );

    expect(await remote.siapkanToken(), isFalse);
    expect(penyimpanan.tulisan, 0);
    expect(penyimpanan.nilai, isNull);
  });

  group('batas ukuran unduhan', () {
    // Batas hanya berguna kalau ia menghentikan bacaan. Memeriksa panjang
    // sesudah seluruh badan masuk memori tidak membatasi apa pun.

    test('badan yang mengaku terlalu besar ditolak sebelum dibaca', () async {
      final remote = BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: _KlienBesar(batasUkuranCadangan + 1),
        penyimpanan: _TokenPalsu('token-uji'),
      );

      await expectLater(
        remote.ambil('b-1'),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.pesan,
            'pesan',
            contains('terlalu besar'),
          ),
        ),
      );
    });

    test('unduhan mengalir berhenti saat melewati batas', () async {
      final potongan = List<int>.filled(1024 * 1024, 120);
      final remote = BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: _KlienMengalir(
          potongan,
          (batasUkuranCadangan ~/ potongan.length) + 1,
        ),
        penyimpanan: _TokenPalsu('token-uji'),
      );

      await expectLater(
        remote.ambil('b-2'),
        throwsA(isA<RemoteBackupFailure>()),
      );
    });

    test('daftar cadangan memakai batas yang sama', () async {
      final remote = BackupRemote(
        urlServer: 'https://cadangan.test',
        klien: _KlienBesar(batasUkuranCadangan + 1),
        penyimpanan: _TokenPalsu('token-uji'),
      );

      await expectLater(remote.daftar(), throwsA(isA<RemoteBackupFailure>()));
    });
  });
}

/// Klien yang balasannya tidak berujung. Pengiriman harus berhenti membaca
/// setelah batas kecil lalu membatalkan langganan; menampung seluruh badan
/// (perilaku `post`) akan menarik potongan keempat dan memicu galat.
class _KlienBalasanPanjang extends http.BaseClient {
  static const int maksPotongan = 3;

  int dibaca = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final potongan = List<int>.filled(32 * 1024, 0);
    Stream<List<int>> aliran() async* {
      while (true) {
        if (dibaca >= maksPotongan) {
          throw StateError('badan balasan dibaca terlalu jauh');
        }
        dibaca++;
        yield potongan;
      }
    }

    return http.StreamedResponse(aliran(), 200);
  }
}

/// Klien yang mengaku mengirim badan sebesar [panjang] tanpa mengalokasikannya,
/// supaya batas unduhan bisa diuji tanpa memori 16 MiB.
class _KlienBesar extends http.BaseClient {
  _KlienBesar(this.panjang);

  final int panjang;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        const Stream<List<int>>.empty(),
        200,
        contentLength: panjang,
      );
}

/// Klien yang mengirim potongan demi potongan tanpa Content-Length.
class _KlienMengalir extends http.BaseClient {
  _KlienMengalir(this.potongan, this.jumlah);

  final List<int> potongan;
  final int jumlah;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        Stream<List<int>>.fromIterable(List.filled(jumlah, potongan)),
        200,
      );
}
