import 'package:acisku/core/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pemeriksaan keutuhan hanya dijalankan setelah sesi yang tidak ditutup rapi,
/// jadi pembacaan hasilnya harus tepat: salah membaca berarti aplikasi
/// menuduh datanya rusak padahal sehat, atau sebaliknya.
void main() {
  group('integritasUtuh', () {
    test('satu baris "ok" berarti sehat', () {
      expect(integritasUtuh(['ok']), isTrue);
    });

    test('spasi di sekitar "ok" dimaafkan', () {
      expect(integritasUtuh([' ok\n']), isTrue);
    });

    test('daftar kosong tidak dianggap sehat', () {
      expect(
        integritasUtuh([]),
        isFalse,
        reason: 'tanpa jawaban, tidak ada dasar menyatakan database sehat',
      );
    });

    test('satu pesan masalah berarti rusak', () {
      expect(
        integritasUtuh(['*** in database main ***\nPage 42 is never used']),
        isFalse,
      );
    });

    test('"ok" yang disertai masalah lain tetap rusak', () {
      expect(
        integritasUtuh(['ok', 'Page 7: rowid out of order']),
        isFalse,
        reason: 'SQLite hanya menjawab "ok" tunggal untuk database sehat',
      );
    });
  });

  test('database sungguhan lolos pemeriksaan', () async {
    final db = AppDatabase.memori();
    addTearDown(db.close);

    await expectLater(pastikanDatabaseUtuh(db), completes);
  });

  test('tutupDatabase aman dipanggil pada koneksi yang sudah ditutup', () async {
    // Reset data menutup koneksi lebih dulu, lalu `onDispose` provider menutup
    // lagi lewat tutupDatabase. Kalau penutupan kedua melempar, pembuangan
    // provider ikut menggantung.
    final db = AppDatabase.memori();
    await tutupDatabase(db);
    await expectLater(tutupDatabase(db), completes);
  });
}
