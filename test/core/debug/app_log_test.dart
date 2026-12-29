import 'package:acisku/core/debug/app_log.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';

/// debug.log is an unencrypted readable file. The structured logger must never
/// write error messages, money amounts, PINs, tokens, notes, or arbitrary text.
void main() {
  final time = DateTime(2026, 3, 10, 12);

  test('pesan galat tidak ikut ditulis, hanya jenisnya', () {
    final row = AppLog.composeRow(
      level: AppLogLevel.error,
      area: AppLogArea.action,
      event: 'transaction_save_failed',
      error: const FundNotEnoughFailure(
        'Dana tabungan tidak cukup. Tersisa Rp300.000.',
      ),
      time: time,
    );

    expect(row, contains('[ERROR] [action] transaction_save_failed'));
    expect(row, contains('FundNotEnoughFailure'));
    expect(row, isNot(contains('Rp')));
    expect(row, isNot(contains('300.000')));
  });

  test('parameter INSERT tidak ikut ke log', () {
    final error = Exception(
      'INSERT INTO transactions (amount) VALUES (?) parameters: 75000',
    );
    final row = AppLog.composeRow(
      level: AppLogLevel.error,
      area: AppLogArea.action,
      event: 'transaction_save_failed',
      error: error,
      time: time,
    );

    expect(row, isNot(contains('75000')));
    expect(row, isNot(contains('parameters')));
  });

  test('field sensitif dan nilai mencurigakan diredaksi', () {
    final row = AppLog.composeRow(
      level: AppLogLevel.info,
      area: AppLogArea.action,
      event: 'transaction_saved',
      fields: {
        'operation': 'create',
        'count': 2,
        'type': 'expense',
        'reason': 'Rp300.000',
      },
      time: time,
    );

    expect(row, contains('[INFO] [action] transaction_saved'));
    expect(row, contains('"operation":"create"'));
    expect(row, contains('"count":2'));
    expect(row, contains('"type":"expense"'));
    expect(row, contains('"reason":"[redacted]"'));
    expect(row, isNot(contains('Rp300.000')));

    final injection = AppLog.composeRow(
      level: AppLogLevel.info,
      area: AppLogArea.action,
      event: 'Bad Event!',
      fields: {'amount': 75000, 'pin': '123456', 'token': 'rahasia'},
      time: time,
    );
    expect(injection, contains('invalid_event'));
    expect(injection, isNot(contains('75000')));
    expect(injection, isNot(contains('123456')));
    expect(injection, isNot(contains('rahasia')));
    expect(injection, isNot(contains('amount')));
    expect(injection, isNot(contains('pin')));
    expect(injection, isNot(contains('token')));
  });

  test('baris baru dirapatkan supaya satu kejadian satu baris', () {
    final row = AppLog.composeRow(
      level: AppLogLevel.error,
      area: AppLogArea.app,
      event: 'error',
      fields: {'reason': 'baris satu\nbaris dua'},
      time: time,
    );

    expect(row.split('\n'), hasLength(1));
    expect(row, contains('baris satu baris dua'));
  });
}
