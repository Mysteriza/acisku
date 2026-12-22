import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// This branch deliberately uses plain SQLite without database encryption.
/// The test locks that behavior so a future dependency change cannot silently
/// turn SQLCipher back on or break the stored data format.
void main() {
  test('database SQLite biasa menyimpan teks apa adanya', () {
    final dir = Directory.systemTemp.createTempSync('acisku_plain');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/uji.db';

    final db = sqlite3.open(path);
    db.execute('CREATE TABLE catatan (isi TEXT)');
    db.execute("INSERT INTO catatan VALUES ('gaji-bulanan')");
    expect(db.select('SELECT isi FROM catatan').first['isi'], 'gaji-bulanan');
    db.close();

    final bytes = File(path).readAsBytesSync();
    final text = String.fromCharCodes(bytes.where((b) => b >= 32 && b < 127));
    expect(text.contains('gaji-bulanan'), isTrue);
  });
}
