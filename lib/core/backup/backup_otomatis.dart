import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../debug/log_debug.dart';
import '../providers.dart';
import '../security/kunci_cadangan.dart';
import 'backup_service.dart';
import 'cadangan_kripto.dart';

/// Cadangan otomatis ke cloud.
///
/// Dua kesempatan, keduanya tanpa dialog:
/// 1. satu kali setiap aplikasi dibuka (setelah layar kunci dilewati),
/// 2. saat aplikasi akan ditutup — lewat tombol Keluar maupun ketika aplikasi
///    ditinggalkan ke latar belakang.
///
/// Keadaan yang membuat pencadangan tidak mungkin dilakukan (token belum
/// diatur, isi belum berubah, PIN belum aktif, jaringan mati) diperlakukan
/// sebagai hal biasa: dilewati tanpa pesan, dicatat ke `debug.log`. Data lokal
/// tidak pernah tersentuh jalur ini.
class BackupOtomatis {
  BackupOtomatis(this._ref);

  final Ref _ref;

  /// Penanda "sudah dicoba pada pembukaan aplikasi ini".
  ///
  /// Disimpan di instance provider, bukan di widget: kunci otomatis bisa
  /// membuang dan membentuk ulang kerangka aplikasi, dan percobaan ulang hanya
  /// berguna kalau pengguna benar-benar membuka aplikasi lagi.
  bool _sudahDibuka = false;

  /// Kunci cadangan dari hash PIN perangkat, tanpa dialog.
  ///
  /// `null` berarti perangkat tidak memakai PIN, sehingga kunci hanya bisa
  /// diperoleh dengan menanyakan PIN — hal yang tidak boleh terjadi di jalur
  /// otomatis.
  Future<KunciCadangan?> kunciTanpaDialog() async {
    final tersimpan = _ref.read(kunciCadanganProvider);
    if (tersimpan != null) return tersimpan;

    final bahan = await _ref.read(pinHasherProvider).bahanCadangan();
    if (bahan == null) return null;

    final kunci = await KunciCadangan.dariHashPin(
      bahan.hash,
      pinSalt: bahan.salt,
    );
    _ref.read(kunciCadanganProvider.notifier).simpan(kunci);
    return kunci;
  }

  /// Menjalankan pencadangan sekali per pembukaan aplikasi.
  Future<void> jalankanSekali() async {
    if (_sudahDibuka) return;
    _sudahDibuka = true;
    await jalankan();
  }

  /// Mengirim cadangan bila memang ada yang perlu dikirim.
  ///
  /// Mengembalikan `true` hanya bila data benar-benar terkirim.
  Future<bool> jalankan() async {
    try {
      final layanan = await _ref.read(backupServiceProvider.future);
      if (!await layanan.punyaToken()) {
        LogDebug.instance.info('Backup otomatis dilewati: token belum diatur.');
        return false;
      }

      final kunci = await kunciTanpaDialog();
      if (kunci == null) {
        LogDebug.instance.info('Backup otomatis dilewati: PIN belum aktif.');
        return false;
      }

      final hasil = await layanan.cadangkan(kunci: kunci);
      LogDebug.instance.info(
        'Backup otomatis: ${hasil.status.name}, ${hasil.jumlahTransaksi} '
        'transaksi.',
      );
      return hasil.status == StatusCadangan.terkirim;
    } on Object catch (e, jejak) {
      // Jaringan mati atau server menolak bukan alasan mengganggu pengguna;
      // kesempatan berikutnya datang saat aplikasi dibuka atau ditutup lagi.
      LogDebug.instance.galat('Backup otomatis gagal', e, jejak);
      return false;
    }
  }
}

final backupOtomatisProvider = Provider<BackupOtomatis>(
  (ref) => BackupOtomatis(ref),
);
