import 'dart:io';

import 'package:acisku/core/crypto/key_manager.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Setiap commit SQLite membayar fsync pada mode jurnal bawaan. WAL memisahkan
/// pembaca dari penulis, dan `synchronous = NORMAL` menghapus fsync kedua.
///
/// Uji ini menjalankan daftar PRAGMA yang sama dengan yang dipakai aplikasi
/// pada database sungguhan, lalu memeriksa keadaan yang benar-benar berlaku —
/// bukan hanya bahwa teksnya ada di dalam daftar.
void main() {
  test('daftar PRAGMA membawa key, WAL, dan synchronous NORMAL', () {
    final daftar = pragmaAwal(formatPragmaKey('00'));
    expect(daftar, contains('PRAGMA journal_mode = WAL;'));
    expect(daftar, contains('PRAGMA synchronous = NORMAL;'));
    // Kunci wajib berbentuk string berkutip berisi literal hex; tanpa kutip,
    // PRAGMA-nya syntax error (dan itulah yang dulu terjadi).
    expect(daftar.first, '''PRAGMA key = "x'00'";''');
  });

  test('WAL benar-benar aktif setelah PRAGMA dijalankan', () async {
    final dir = await Directory.systemTemp.createTemp('acisku_pragma');
    final berkas = p.join(dir.path, 'uji.db');

    final db = sqlite3.open(berkas);
    addTearDown(() {
      db.close();
      try {
        dir.deleteSync(recursive: true);
      } on Object {
        // Berkas sementara yang tertinggal tidak menggagalkan uji.
      }
    });

    for (final sql in pragmaAwal(formatPragmaKey('00'))) {
      db.execute(sql);
    }

    final mode = db.select('PRAGMA journal_mode');
    final sinkron = db.select('PRAGMA synchronous');

    expect(
      (mode.single.values.first as String).toLowerCase(),
      'wal',
      reason: 'tanpa WAL, pembaca menunggu penulis dan commit lebih mahal',
    );
    expect(
      // 1 = NORMAL.
      sinkron.single.values.first,
      1,
      reason: 'synchronous harus NORMAL, bukan FULL (2)',
    );

    // WAL baru membuat berkas pendamping setelah ada penulisan; kehadirannya
    // membuktikan jalur tulis memang melewati WAL, bukan jurnal bawaan.
    db.execute('CREATE TABLE uji (nilai INTEGER)');
    db.execute('INSERT INTO uji VALUES (1)');
    expect(File('$berkas-wal').existsSync(), isTrue);
  });
}
