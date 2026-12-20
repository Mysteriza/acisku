import 'dart:convert';

import 'package:acisku/core/backup/backup_remote.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TokenFake implements StorageToken {
  _TokenFake([this.value]);

  String? value;
  int writes = 0;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String newValue) async {
    writes += 1;
    value = newValue;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

class _TokenBroken implements StorageToken {
  @override
  Future<String?> read() async => throw StateError('keystore mati');

  @override
  Future<void> write(String value) async => throw StateError('keystore mati');

  @override
  Future<void> delete() async => throw StateError('keystore mati');
}

void main() {
  final payload = <String, Object?>{
    'schemaVersion': 4,
    'transactions': [
      {'id': 'tx-1', 'type': 'expense', 'amount': 25000},
    ],
  };

  BackupRemote client(http.Client handal, {String? token = 'token-uji'}) =>
      BackupRemote(
        urlServer: 'https://cadangan.test',
        client: handal,
        storage: _TokenFake(token),
      );

  test('URL server kosong dianggap kegagalan permanen', () async {
    final remote = BackupRemote(
      urlServer: '',
      client: MockClient((_) async => http.Response('{}', 200)),
      storage: _TokenFake('token-uji'),
    );

    await expectLater(
      remote.send(payload),
      throwsA(
        isA<RemoteBackupFailure>()
            .having((e) => e.permanent, 'permanent', isTrue)
            .having((e) => e.message, 'message', contains('belum diatur')),
      ),
    );
  });

  test('balasan pengiriman dibaca sebentar lalu dihentikan', () async {
    final length = _ClientResponseLength();
    final remote = client(length);

    await remote.send(payload);

    // Two 32 KiB chunks are enough to get past the 64 KiB limit. If it's the body
    // accommodated intact, the client will withdraw the third piece and throw the error.
    expect(length.readCount, lessThanOrEqualTo(_ClientResponseLength.maxPiece));
  });

  test('mengirim muatan ke /backup dengan header Bearer', () async {
    late http.Request caught;
    final remote = client(
      MockClient((request) async {
        caught = request;
        return http.Response('{"ok":true,"id":"b-1"}', 200);
      }),
    );

    await remote.send(payload);

    expect(caught.method, 'POST');
    expect(caught.url.toString(), 'https://cadangan.test/backup');
    expect(caught.headers['Authorization'], 'Bearer token-uji');
    expect(caught.headers['Content-Type'], startsWith('application/json'));

    final body = jsonDecode(caught.body) as Map<String, Object?>;
    expect(body['schemaVersion'], 4);
    final sent = (body['transactions']! as List).single;
    expect(sent, (payload['transactions']! as List).single);
  });

  test('tanpa token tidak ada permintaan sama sekali', () async {
    var called = 0;
    final remote = client(
      MockClient((_) async {
        called += 1;
        return http.Response('{"ok":true}', 200);
      }),
      token: null,
    );

    await expectLater(
      remote.send(payload),
      throwsA(isA<RemoteBackupFailure>()),
    );
    expect(called, 0);
    expect(await remote.haveToken(), isFalse);
  });

  test('token ditolak memberi pesan token salah', () async {
    final remote = client(
      MockClient((_) async => http.Response('{"ok":false}', 401)),
    );

    await expectLater(
      remote.send(payload),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.message,
          'pesan',
          contains('Token'),
        ),
      ),
    );
  });

  test('jaringan gagal memberi pesan koneksi, bukan kode HTTP', () async {
    final remote = client(
      MockClient((_) async => throw http.ClientException('putus')),
    );

    await expectLater(
      remote.send(payload),
      throwsA(
        isA<RemoteBackupFailure>().having(
          (e) => e.message,
          'pesan',
          contains('koneksi'),
        ),
      ),
    );
  });

  test('daftar membaca id, waktu, dan ukuran', () async {
    final remote = client(
      MockClient(
        (request) async => http.Response(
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

    final list = await remote.list();

    expect(list.map((e) => e.id), ['b-2', 'b-1']);
    expect(list.first.size, 1200);
    expect(list.first.time?.toUtc(), DateTime.utc(2026, 10, 25, 10));
  });

  test('daftar kosong dikembalikan sebagai list kosong', () async {
    final remote = client(
      MockClient((_) async => http.Response('{"backups":[]}', 200)),
    );

    expect(await remote.list(), isEmpty);
  });

  test('ambil mengembalikan isi cadangan apa adanya', () async {
    late Uri address;
    final remote = client(
      MockClient((request) async {
        address = request.url;
        return http.Response('{"schemaVersion":4,"transactions":[]}', 200);
      }),
    );

    final content = await remote.fetch('b 1');

    expect(address.toString(), 'https://cadangan.test/backup/b%201');
    expect(content['schemaVersion'], 4);
  });

  test('penyimpanan aman rusak tidak membuat aplikasi gagal', () async {
    final backup = BackupRemote(
      urlServer: 'https://cadangan.test',
      client: MockClient((_) async => http.Response('{"ok":true}', 200)),
      storage: _TokenBroken(),
    );

    expect(await backup.haveToken(), isFalse);
    await expectLater(
      backup.send(payload),
      throwsA(isA<RemoteBackupFailure>()),
    );
  });

  test('token bisa disimpan dan dihapus dari aplikasi', () async {
    final storage = _TokenFake();
    final remote = BackupRemote(
      urlServer: 'https://cadangan.test',
      client: MockClient((_) async => http.Response('{"ok":true}', 200)),
      storage: storage,
    );

    await remote.saveToken('  token-baru  ');
    expect(storage.value, 'token-baru');
    expect(await remote.haveToken(), isTrue);

    await remote.deleteToken();
    expect(storage.value, isNull);
    expect(await remote.haveToken(), isFalse);
  });

  test('siapkanToken tidak menulis apa pun tanpa token dari build', () async {
    final storage = _TokenFake();
    final remote = BackupRemote(
      urlServer: 'https://cadangan.test',
      client: MockClient((_) async => http.Response('{"ok":true}', 200)),
      storage: storage,
    );

    expect(await remote.prepareToken(), isFalse);
    expect(storage.writes, 0);
    expect(storage.value, isNull);
  });

  group('batas ukuran unduhan', () {
    // Limits are only useful if they stop reading. Check length
    // once the entire body is in the memory does not limit anything.

    test('badan yang mengaku terlalu besar ditolak sebelum dibaca', () async {
      final remote = BackupRemote(
        urlServer: 'https://cadangan.test',
        client: _ClientLarge(limitSizeBackup + 1),
        storage: _TokenFake('token-uji'),
      );

      await expectLater(
        remote.fetch('b-1'),
        throwsA(
          isA<RemoteBackupFailure>().having(
            (e) => e.message,
            'pesan',
            contains('terlalu besar'),
          ),
        ),
      );
    });

    test('unduhan mengalir berhenti saat melewati batas', () async {
      final piece = List<int>.filled(1024 * 1024, 120);
      final remote = BackupRemote(
        urlServer: 'https://cadangan.test',
        client: _ClientFlowing(piece, (limitSizeBackup ~/ piece.length) + 1),
        storage: _TokenFake('token-uji'),
      );

      await expectLater(
        remote.fetch('b-2'),
        throwsA(isA<RemoteBackupFailure>()),
      );
    });

    test('daftar cadangan memakai batas yang sama', () async {
      final remote = BackupRemote(
        urlServer: 'https://cadangan.test',
        client: _ClientLarge(limitSizeBackup + 1),
        storage: _TokenFake('token-uji'),
      );

      await expectLater(remote.list(), throwsA(isA<RemoteBackupFailure>()));
    });
  });
}

/// Clients whose replies are endless. Delivery must stop reading
/// after a small limit then cancel the subscription; accommodates the whole body
/// (behavior `post`) will pull the fourth chunk and trigger an error.
class _ClientResponseLength extends http.BaseClient {
  static const int maxPiece = 3;

  int readCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final piece = List<int>.filled(32 * 1024, 0);
    Stream<List<int>> flow() async* {
      while (true) {
        if (readCount >= maxPiece) {
          throw StateError('badan balasan dibaca terlalu jauh');
        }
        readCount++;
        yield piece;
      }
    }

    return http.StreamedResponse(flow(), 200);
  }
}

/// Clients who claim to send a body of [length] without allocating it,
/// so download limits can be tested without 16 MiB memory.
class _ClientLarge extends http.BaseClient {
  _ClientLarge(this.length);

  final int length;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        const Stream<List<int>>.empty(),
        200,
        contentLength: length,
      );
}

/// Clients that send chunk by chunk without Content-Length.
class _ClientFlowing extends http.BaseClient {
  _ClientFlowing(this.piece, this.amount);

  final List<int> piece;
  final int amount;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        Stream<List<int>>.fromIterable(List.filled(amount, piece)),
        200,
      );
}
