import 'dart:io';

import 'package:acisku/core/crypto/key_manager.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Each SQLite commit pays fsync in the built-in journal mode. WAL separates
/// reader from the writer, and `synchronous = NORMAL` removes the second fsync.
///
/// This test runs the same PRAGMA list that the application uses
/// on a real database, then checking the state that actually applies —
/// not just that the text is in the list.
void main() {
  test('daftar PRAGMA membawa key, WAL, dan synchronous NORMAL', () {
    final list = pragmaStart(formatPragmaKey('00'));
    expect(list, contains('PRAGMA journal_mode = WAL;'));
    expect(list, contains('PRAGMA synchronous = NORMAL;'));
    // The key must be a quoted string containing hex literals; without quotes,
    // The PRAGMA syntax error (and that's what used to happen).
    expect(list.first, '''PRAGMA key = "x'00'";''');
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

    for (final sql in pragmaStart(formatPragmaKey('00'))) {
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

    // WAL only creates accompanying files after writing; his presence
    // proves the write path does go through WAL, not the default journal.
    db.execute('CREATE TABLE uji (value INTEGER)');
    db.execute('INSERT INTO uji VALUES (1)');
    expect(File('$file-wal').existsSync(), isTrue);
  });
}
