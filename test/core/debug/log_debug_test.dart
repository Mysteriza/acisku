import 'package:acisku/core/debug/log_debug.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';

/// `debug.log` adalah berkas biasa di penyimpanan aplikasi, bukan database
/// terenkripsi, dan isinya bisa disalin lewat layar Log debug. Karena itu
/// **tidak boleh** ada nominal uang yang masuk ke sana.
///
/// Dua sumber kebocoran yang nyata:
/// - `DanaTidakCukupFailure` menyebut sisa dana ("Tersisa Rp300.000").
/// - `SqliteException` dari pelanggaran `CHECK`/kunci asing menyertakan seluruh
///   parameter `INSERT`, termasuk nominal dan id.
///
/// Aturannya dijalankan di satu tempat ([LogDebug.galat]), jadi uji ini menjaga
/// seluruh pemanggil sekaligus.
void main() {
  final waktu = DateTime(2026, 3, 10, 12);

  test('pesan galat tidak ikut ditulis, hanya jenisnya', () {
    final baris = LogDebug.susunBaris(
      tingkat: TingkatLog.galat,
      pesan: 'Transaksi gagal disimpan',
      kesalahan: const DanaTidakCukupFailure(
        'Dana tabungan tidak cukup. Tersisa Rp300.000.',
      ),
      waktu: waktu,
    );

    expect(baris, contains('DanaTidakCukupFailure'));
    expect(baris, isNot(contains('Rp')));
    expect(baris, isNot(contains('300.000')));
  });

  test('parameter INSERT tidak ikut ke log', () {
    // Bentuk pesan SQLite yang sebenarnya memuat seluruh nilai baris.
    final galat = Exception(
      'INSERT INTO transactions (nominal) VALUES (?) parameters: 75000',
    );
    final baris = LogDebug.susunBaris(
      tingkat: TingkatLog.galat,
      pesan: 'Transaksi gagal disimpan',
      kesalahan: galat,
      waktu: waktu,
    );

    expect(baris, isNot(contains('75000')));
    expect(baris, isNot(contains('parameters')));
  });

  test('tanpa objek galat, pesan apa adanya tetap ditulis', () {
    final baris = LogDebug.susunBaris(
      tingkat: TingkatLog.info,
      pesan: 'Transaksi baru: pengeluaran.',
      waktu: waktu,
    );

    expect(baris, contains('[INFO]'));
    expect(baris, contains('Transaksi baru: pengeluaran.'));
    expect(baris, contains('2026-03-10'));
  });

  test('baris baru dirapatkan supaya satu kejadian satu baris', () {
    final baris = LogDebug.susunBaris(
      tingkat: TingkatLog.galat,
      pesan: 'baris satu\nbaris dua',
      waktu: waktu,
    );

    expect(baris.split('\n'), hasLength(1));
    expect(baris, contains('⏎'));
  });
}
