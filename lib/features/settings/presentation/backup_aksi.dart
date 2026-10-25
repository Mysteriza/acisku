import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backup/backup_service.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';

/// Cadangan manual ke cloud: konfirmasi dulu, lalu kabari hasilnya.
///
/// Dipakai dari dua tempat — tarik Beranda ke bawah dan tombol di Pengaturan →
/// Cadangan — supaya kalimat konfirmasi dan pesan hasilnya selalu sama.
///
/// Mengembalikan hasil bila pengguna menyetujui dan pengiriman berjalan; `null`
/// bila dibatalkan atau gagal.
Future<HasilCadangan?> backupManualKeCloud(
  BuildContext context,
  WidgetRef ref,
) async {
  final setuju = await showDialog<bool>(
    context: context,
    builder: (konteks) => AlertDialog(
      title: const Text('Backup ke cloud?'),
      content: const Text(
        'Data transaksi, dompet, kategori, dan target akan dikirim ke server '
        'cadangan.\n\nBila isinya sama dengan backup terakhir, pengiriman '
        'dilewati.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(konteks, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(konteks, true),
          child: const Text('Backup'),
        ),
      ],
    ),
  );
  if (setuju != true || !context.mounted) return null;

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
      StatusCadangan.tidakBerubah =>
        'Tidak ada perubahan sejak backup terakhir, jadi tidak dikirim ulang.',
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
