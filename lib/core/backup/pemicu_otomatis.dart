import '../settings/settings_repository.dart';
import 'backup_service.dart';

const Duration jedaMinimumPercobaan = Duration(minutes: 10);
const Duration umurBackupMaksimal = Duration(hours: 24);

/// Aturan kapan backup otomatis boleh dijalankan.
///
/// Dipisah dari efek samping supaya bisa diuji tanpa database, jaringan,
/// maupun Google Drive.
bool bolehBackupOtomatis({
  required DateTime sekarang,
  required bool perluBackup,
  required DateTime? backupTerakhir,
  required DateTime? percobaanTerakhir,
  required DateTime? gagalTerakhir,
}) {
  final sudahBasi =
      backupTerakhir == null ||
      sekarang.difference(backupTerakhir) >= umurBackupMaksimal;
  if (!perluBackup && !sudahBasi) return false;

  if (percobaanTerakhir != null &&
      sekarang.difference(percobaanTerakhir) < jedaMinimumPercobaan) {
    return false;
  }

  // Satu kegagalan per hari sudah cukup; mencoba ulang terus hanya menguras
  // baterai dan kuota tanpa mengubah hasil.
  if (gagalTerakhir != null && _hariSama(gagalTerakhir, sekarang)) return false;

  return true;
}

/// Backup otomatis saat aplikasi dibuka.
///
/// Berjalan hanya bila passphrase pemulihan sudah dibuat, karena tanpa
/// passphrase cadangan hanya berguna di perangkat ini.
class PemicuOtomatis {
  PemicuOtomatis({
    required this.layanan,
    required this.repo,
    required this.punyaPassphrase,
    required this.mintaToken,
    DateTime Function()? jam,
  }) : _jam = jam ?? DateTime.now;

  final BackupService layanan;
  final SettingsRepository repo;
  final Future<bool> Function() punyaPassphrase;
  final Future<String?> Function() mintaToken;
  final DateTime Function() _jam;

  /// Mengembalikan `true` bila cadangan benar-benar terkirim.
  Future<bool> mungkinJalankan() async {
    final sekarang = _jam();

    final boleh = bolehBackupOtomatis(
      sekarang: sekarang,
      perluBackup: await repo.backupPerlu(),
      backupTerakhir: await repo.backupTerakhir(),
      percobaanTerakhir: await repo.backupPercobaanTerakhir(),
      gagalTerakhir: await repo.backupGagalTerakhir(),
    );
    if (!boleh) return false;
    if (!await punyaPassphrase()) return false;

    // Tanpa token Drive tidak ada yang bisa diunggah; ini bukan kegagalan,
    // jadi tidak dicatat sebagai percobaan.
    final token = await mintaToken();
    if (token == null) return false;

    await repo.setBackupPercobaanTerakhir(sekarang);
    try {
      await layanan.unggah(token, await layanan.berkas());
      await repo.setBackupTerakhir(sekarang);
      await repo.setBackupPerlu(false);
      return true;
    } on Object {
      await repo.setBackupGagalTerakhir(sekarang);
      return false;
    }
  }
}

bool _hariSama(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
