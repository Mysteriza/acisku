import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Proving that the SQLite build used is really SQLCipher.
///
/// Without SQLCipher, `PRAGMA key` is ignored and the contents of the table will be read as
/// plain text in the database file.
void main() {
  test('database dengan PRAGMA key tidak menyimpan teks polos', () {
    final dir = Directory.systemTemp.createTempSync('acisku_spike');
    final path = '${dir.path}/uji.db';

    final db = sqlite3.open(path);
    db.execute("PRAGMA key = 'kunci-uji-32-byte-acak-0123456789';");
    db.execute('CREATE TABLE rahasia (isi TEXT)');
    db.execute("INSERT INTO rahasia VALUES ('gaji-bulanan-rahasia')");
    expect(
      db.select('SELECT isi FROM rahasia').first['isi'],
      'gaji-bulanan-rahasia',
    );
    db.close();

    final bytes = File(path).readAsBytesSync();
    final text = String.fromCharCodes(bytes.where((b) => b >= 32 && b < 127));
    expect(
      text.contains('gaji-bulanan-rahasia'),
      isFalse,
      reason: 'Isi tabel terbaca sebagai teks polos. SQLCipher tidak aktif.',
    );

    dir.deleteSync(recursive: true);
  });

  test('database terenkripsi menolak dibuka tanpa kunci yang benar', () {
    final dir = Directory.systemTemp.createTempSync('acisku_spike_2');
    final path = '${dir.path}/uji.db';

    final db = sqlite3.open(path);
    db.execute("PRAGMA key = 'kunci-benar';");
    db.execute('CREATE TABLE rahasia (isi TEXT)');
    db.close();

    final wrong = sqlite3.open(path);
    wrong.execute("PRAGMA key = 'kunci-salah';");
    expect(
      () => wrong.select('SELECT * FROM rahasia'),
      throwsA(isA<SqliteException>()),
    );
    wrong.close();

    dir.deleteSync(recursive: true);
  });
}
