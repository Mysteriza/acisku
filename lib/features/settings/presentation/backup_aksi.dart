import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backup/backup_service.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';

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

  try {
    final layanan = await ref.read(backupServiceProvider.future);
    final hasil = await layanan.cadangkan();

    pesan(switch (hasil.status) {
      StatusCadangan.terkirim =>
        'Backup berhasil: ${hasil.jumlahTransaksi} transaksi terkirim.',
      StatusCadangan.tidakBerubah => 'Tidak ada yang perlu dicadangkan.',
    });
    return hasil;
  } on AciskuFailure catch (e) {
    pesan(e.pesan);
    return null;
  } on Object {
    pesan('Backup gagal. Coba lagi nanti.');
    return null;
  }
}
