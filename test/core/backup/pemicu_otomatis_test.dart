import 'package:acisku/core/backup/pemicu_otomatis.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sekarang = DateTime(2026, 10, 25, 9, 0);

  test('berjalan bila data berubah sejak cadangan terakhir', () {
    expect(
      bolehBackupOtomatis(
        sekarang: sekarang,
        perluBackup: true,
        backupTerakhir: sekarang.subtract(const Duration(hours: 1)),
        percobaanTerakhir: null,
        gagalTerakhir: null,
      ),
      isTrue,
    );
  });

  test('berjalan bila cadangan sudah lebih dari 24 jam', () {
    expect(
      bolehBackupOtomatis(
        sekarang: sekarang,
        perluBackup: false,
        backupTerakhir: sekarang.subtract(const Duration(hours: 25)),
        percobaanTerakhir: null,
        gagalTerakhir: null,
      ),
      isTrue,
    );
  });

  test('tidak berjalan bila cadangan masih baru dan tidak ada perubahan', () {
    expect(
      bolehBackupOtomatis(
        sekarang: sekarang,
        perluBackup: false,
        backupTerakhir: sekarang.subtract(const Duration(hours: 2)),
        percobaanTerakhir: null,
        gagalTerakhir: null,
      ),
      isFalse,
    );
  });

  test('tidak mencoba lagi dalam 10 menit sejak percobaan terakhir', () {
    expect(
      bolehBackupOtomatis(
        sekarang: sekarang,
        perluBackup: true,
        backupTerakhir: null,
        percobaanTerakhir: sekarang.subtract(const Duration(minutes: 4)),
        gagalTerakhir: null,
      ),
      isFalse,
    );
  });

  test('gagal sekali sehari dianggap cukup', () {
    expect(
      bolehBackupOtomatis(
        sekarang: sekarang,
        perluBackup: true,
        backupTerakhir: null,
        percobaanTerakhir: sekarang.subtract(const Duration(hours: 3)),
        gagalTerakhir: sekarang.subtract(const Duration(hours: 2)),
      ),
      isFalse,
    );
  });

  test('kegagalan kemarin tidak lagi menghalangi hari ini', () {
    expect(
      bolehBackupOtomatis(
        sekarang: sekarang,
        perluBackup: true,
        backupTerakhir: null,
        percobaanTerakhir: sekarang.subtract(const Duration(hours: 20)),
        gagalTerakhir: DateTime(2026, 10, 24, 8, 0),
      ),
      isTrue,
    );
  });
}
