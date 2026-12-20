import 'package:acisku/core/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Integrity checks are only run after sessions that are not closed neatly,
/// so the reading of the results must be correct: wrong reading means application
/// accusing the data of being damaged even though it is healthy, or vice versa.
void main() {
  group('integritasUtuh', () {
    test('satu baris "ok" berarti sehat', () {
      expect(integrityIntact(['ok']), isTrue);
    });

    test('spasi di sekitar "ok" dimaafkan', () {
      expect(integrityIntact([' ok\n']), isTrue);
    });

    test('daftar kosong tidak dianggap sehat', () {
      expect(
        integrityIntact([]),
        isFalse,
        reason: 'tanpa jawaban, tidak ada dasar menyatakan database sehat',
      );
    });

    test('satu pesan masalah berarti rusak', () {
      expect(
        integrityIntact(['*** in database main ***\nPage 42 is never used']),
        isFalse,
      );
    });

    test('"ok" yang disertai masalah lain tetap rusak', () {
      expect(
        integrityIntact(['ok', 'Page 7: rowid out of order']),
        isFalse,
        reason: 'SQLite hanya menjawab "ok" tunggal untuk database sehat',
      );
    });
  });

  test('database sungguhan lolos pemeriksaan', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);

    await expectLater(makeSureDatabaseIntact(db), completes);
  });

  test('tutupDatabase aman dipanggil pada koneksi yang sudah ditutup', () async {
    // Data reset closes the connection first, then `onDispose` provider closes
    // again via closeDatabase. If the second close throws, discard
    // the provider also hangs up.
    final db = AppDatabase.memory();
    await closeDatabase(db);
    await expectLater(closeDatabase(db), completes);
  });
}
