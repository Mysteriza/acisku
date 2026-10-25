import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Membuktikan bahwa build SQLite yang dipakai benar-benar SQLCipher.
///
/// Tanpa SQLCipher, `PRAGMA key` diabaikan dan isi tabel akan terbaca sebagai
/// teks polos di dalam berkas database.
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
    final teks = String.fromCharCodes(bytes.where((b) => b >= 32 && b < 127));
    expect(
      teks.contains('gaji-bulanan-rahasia'),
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

    final salah = sqlite3.open(path);
    salah.execute("PRAGMA key = 'kunci-salah';");
    expect(
      () => salah.select('SELECT * FROM rahasia'),
      throwsA(isA<SqliteException>()),
    );
    salah.close();

    dir.deleteSync(recursive: true);
  });
}
