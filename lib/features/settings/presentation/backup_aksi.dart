import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/backup_otomatis.dart';
import '../../../core/backup/backup_remote.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/backup/cadangan_kripto.dart';
import '../../../core/crypto/key_manager.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/security/kunci_cadangan.dart';
import '../../../core/widgets/dialog_pin.dart';

/// Mengambil kunci cadangan untuk sesi ini.
///
/// Urutannya:
/// 1. kunci sesi yang sudah disiapkan saat aplikasi dibuka;
/// 2. **hash PIN yang tersimpan di Android Keystore** → HKDF, tanpa bertanya
///    apa pun (ini jalur normal, termasuk saat masuk pakai sidik jari);
/// 3. hanya bila perangkat tidak memakai PIN sama sekali: minta PIN sekali.
///
/// Jadi mencadangkan tidak pernah meminta PIN selama PIN aplikasi aktif.
Future<KunciCadangan?> ambilKunciCadangan(
  BuildContext context,
  WidgetRef ref, {
  String alasan =
      'Perangkat ini tidak memakai PIN. Masukkan PIN untuk mengunci cadangan. '
      'PIN tidak ikut terkirim ke server.',
}) async {
  final tersimpan = ref.read(kunciCadanganProvider);
  if (tersimpan != null) return tersimpan;

  final dariHash = await ref.read(backupOtomatisProvider).kunciTanpaDialog();
  if (dariHash != null) return dariHash;

  if (!context.mounted) return null;
  final pin = await mintaPin(
    context,
    judul: 'PIN untuk mengenkripsi',
    pesan: alasan,
    label: 'PIN cadangan',
  );
  if (pin == null) return null;

  // Tanpa PIN tersimpan, salt PIN dibuat baru dan ikut ditulis ke amplop,
  // sehingga perangkat lain tetap bisa membukanya dengan PIN yang sama.
  final kunci = await KunciCadangan.dariPin(pin, pinSalt: acakByte(16));
  ref.read(kunciCadanganProvider.notifier).simpan(kunci);
  return kunci;
}

/// Memulihkan satu cadangan, meminta PIN hanya bila memang perlu.
///
/// Pemulihan pada perangkat yang PIN-nya sama berjalan sendiri; perangkat baru
/// tetap diminta PIN yang dipakai saat cadangan dibuat.
///
/// Dipakai halaman Cadangan maupun langkah onboarding, supaya aturannya sama
/// di kedua tempat.
Future<HasilPemulihan> pulihkanDenganPin(
  BuildContext context,
  WidgetRef ref, {
  required BackupService layanan,
  required CadanganInfo cadangan,
}) async {
  final pratinjau = await pratinjauDenganPin(
    context,
    ref,
    layanan: layanan,
    cadangan: cadangan,
  );
  return layanan.terapkanPratinjau(pratinjau);
}

/// Mengunduh dan membuka satu cadangan tanpa mengganti data lokal.
///
/// Dipisah dari pemulihan supaya pengguna bisa melihat isinya lebih dulu.
/// PIN diminta di sini karena membuka amplop memang butuh PIN — setelah tahap
/// ini isinya sudah ada di memori, jadi konfirmasi tidak perlu meminta lagi.
Future<PratinjauPemulihan> pratinjauDenganPin(
  BuildContext context,
  WidgetRef ref, {
  required BackupService layanan,
  required CadanganInfo cadangan,
}) async {
  final bahan = await ref.read(pinHasherProvider).bahanCadangan();

  String? pin;
  if (await layanan.perluPin(cadangan, bahan: bahan)) {
    if (!context.mounted) {
      throw const RemoteBackupFailure('Pemulihan dibatalkan.');
    }
    pin = await mintaPin(
      context,
      judul: 'PIN cadangan',
      pesan: 'Masukkan PIN yang dipakai saat cadangan dibuat.',
      label: 'PIN saat backup',
    );
    if (pin == null) {
      throw const RemoteBackupFailure('Pemulihan dibatalkan.');
    }
  }

  try {
    final pratinjau = await layanan.bukaPratinjau(
      cadangan,
      pin: pin,
      bahan: bahan,
    );
    LogDebug.instance.info(
      'Pratinjau pemulihan: ${pratinjau.jumlahTransaksi} transaksi, '
      'PIN ${pin == null ? 'dari perangkat' : 'diketik'}.',
    );
    return pratinjau;
  } on Object catch (e, jejak) {
    LogDebug.instance.galat('Pratinjau pemulihan gagal', e, jejak);
    rethrow;
  }
}

/// Cadangan manual ke cloud, langsung tanpa dialog konfirmasi.
///
/// Menarik Beranda ke bawah sudah merupakan niat pengguna, jadi dialog "mau
/// backup?" hanya menambah satu ketukan. Bila isi database tidak berubah sejak
/// cadangan terakhir, pengiriman dilewati dan pesannya menyebut hal itu.
///
/// Mengembalikan hasil bila pengiriman berjalan; `null` bila gagal.
Future<HasilCadangan?> backupManualKeCloud(
  BuildContext context,
  WidgetRef ref,
) async {
  final messenger = ScaffoldMessenger.of(context);
  void pesan(String teks) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  final kunci = await ambilKunciCadangan(context, ref);
  if (kunci == null) {
    pesan('Backup dibatalkan: PIN tidak diisi.');
    return null;
  }

  try {
    final layanan = await ref.read(backupServiceProvider.future);
    final hasil = await layanan.cadangkan(kunci: kunci);

    LogDebug.instance.info(
      'Backup: ${hasil.status.name}, ${hasil.jumlahTransaksi} transaksi.',
    );
    pesan(switch (hasil.status) {
      StatusCadangan.terkirim => 'Backup berhasil!',
      StatusCadangan.tidakBerubah => 'Tidak ada yang perlu dicadangkan.',
    });
    return hasil;
  } on AciskuFailure catch (e) {
    LogDebug.instance.galat('Backup gagal', e.pesan);
    pesan(e.pesan);
    return null;
  } on Object catch (e, jejak) {
    LogDebug.instance.galat('Backup gagal', e, jejak);
    pesan('Backup gagal. Coba lagi nanti.');
    return null;
  }
}
