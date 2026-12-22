import 'dart:io';

import 'package:acisku/core/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Each SQLite commit pays fsync in the built-in journal mode. WAL separates
/// reader from the writer, and `synchronous = NORMAL` removes the second fsync.
///
/// This test runs the same PRAGMA list that the application uses on a real
/// plain SQLite database, then checks the state that actually applies.
void main() {
  test('daftar PRAGMA hanya membawa WAL dan synchronous NORMAL', () {
    final list = pragmaStart();
    expect(list, contains('PRAGMA journal_mode = WAL;'));
    expect(list, contains('PRAGMA synchronous = NORMAL;'));
    expect(list.any((sql) => sql.contains('key')), isFalse);
    expect(list.any((sql) => sql.contains('cipher')), isFalse);
  });

  test('WAL benar-benar aktif setelah PRAGMA dijalankan', () async {
    final dir = await Directory.systemTemp.createTemp('acisku_pragma');
    final file = p.join(dir.path, 'uji.db');

    final db = sqlite3.open(file);
    addTearDown(() {
      db.close();
      try {
        dir.deleteSync(recursive: true);
      } on Object {
        // Lingering temporary files do not fail the test.
      }
    });

    for (final sql in pragmaStart()) {
      db.execute(sql);
    }

    final mode = db.select('PRAGMA journal_mode');
    final sync = db.select('PRAGMA synchronous');

    expect(
      (mode.single.values.first as String).toLowerCase(),
      'wal',
      reason: 'tanpa WAL, pembaca menunggu penulis dan commit lebih mahal',
    );
    expect(
      // 1 = NORMAL.
      sync.single.values.first,
      1,
      reason: 'synchronous harus NORMAL, bukan FULL (2)',
    );

    db.execute('CREATE TABLE uji (value INTEGER)');
    db.execute('INSERT INTO uji VALUES (1)');
    expect(File('$file-wal').existsSync(), isTrue);
  });
}
