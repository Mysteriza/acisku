import 'package:acisku/core/debug/log_debug.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';

/// `debug.log` is a regular file in application storage, not a database
/// is encrypted, and its contents can be copied via the Debug log screen. Because of that
/// **no amount of money can go in there.
///
/// Two obvious sources of leaks:
/// - `DanaTidakCukupFailure` mentions remaining funds ("Remaining IDR 300,000").
/// - `SqliteException` from violation `CHECK`/foreign key includes entire
///   `INSERT` parameters, including nominal and id.
///
/// The rules are executed in one place ([LogDebug.error]), so this test is guarded
/// all callers at once.
void main() {
  final time = DateTime(2026, 3, 10, 12);

  test('pesan galat tidak ikut ditulis, hanya jenisnya', () {
    final row = LogDebug.composeRow(
      rate: RateLog.error,
      message: 'Transaksi gagal disimpan',
      error: const FundNotEnoughFailure(
        'Dana tabungan tidak cukup. Tersisa Rp300.000.',
      ),
      time: time,
    );

    expect(row, contains('FundNotEnoughFailure'));
    expect(row, isNot(contains('Rp')));
    expect(row, isNot(contains('300.000')));
  });

  test('parameter INSERT tidak ikut ke log', () {
    // The actual SQLite message form contains the entire row value.
    final error = Exception(
      'INSERT INTO transactions (nominal) VALUES (?) parameters: 75000',
    );
    final row = LogDebug.composeRow(
      rate: RateLog.error,
      message: 'Transaksi gagal disimpan',
      error: error,
      time: time,
    );

    expect(row, isNot(contains('75000')));
    expect(row, isNot(contains('parameters')));
  });

  test('tanpa objek galat, pesan apa adanya tetap ditulis', () {
    final row = LogDebug.composeRow(
      rate: RateLog.info,
      message: 'Transaksi baru: pengeluaran.',
      time: time,
    );

    expect(row, contains('[INFO]'));
    expect(row, contains('Transaksi baru: pengeluaran.'));
    expect(row, contains('2026-03-10'));
  });

  test('baris baru dirapatkan supaya satu kejadian satu baris', () {
    final row = LogDebug.composeRow(
      rate: RateLog.error,
      message: 'baris satu\nbaris dua',
      time: time,
    );

    expect(row.split('\n'), hasLength(1));
    expect(row, contains('⏎'));
  });
}
