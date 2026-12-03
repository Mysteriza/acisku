import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Konfirmasi dua lapis untuk tindakan yang memusnahkan data.
///
/// Lapis pertama sengaja mudah (ya/tidak) karena pengguna mungkin ragu.
/// Lapis kedua menuntut kata kunci diketik, sehingga tidak mungkin terpicu
/// oleh ketukan tidak sengaja.
Future<bool> konfirmasiHapus(
  BuildContext context, {
  required String judul,
  required String pesan,
  String kataKunci = 'KONFIRMASI',
}) async {
  final lanjut = await showDialog<bool>(
    context: context,
    builder: (konteks) => AlertDialog(
      title: Text(judul),
      content: Text(pesan),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(konteks, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(konteks, true),
          child: const Text('Ya, lanjutkan'),
        ),
      ],
    ),
  );

  if (lanjut != true) return false;
  if (!context.mounted) return false;

  final pengendali = TextEditingController();
  try {
    final cocok = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Konfirmasi terakhir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ketik $kataKunci untuk melanjutkan. Tindakan ini tidak bisa '
              'dibatalkan.',
            ),
            const SizedBox(height: Spacing.md),
            TextField(controller: pengendali, autofocus: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(konteks, pengendali.text.trim() == kataKunci),
            child: const Text('Hapus permanen'),
          ),
        ],
      ),
    );
    return cocok == true;
  } finally {
    pengendali.dispose();
  }
}

/// Konfirmasi satu lapis untuk penghapusan kecil yang masih bisa dipulihkan
/// secara manual, misalnya satu transaksi.
///
/// [pesan] opsional: beberapa konfirmasi cukup judul saja.
Future<bool> konfirmasiSederhana(
  BuildContext context, {
  required String judul,
  String? pesan,
  String labelYa = 'Hapus',
}) async {
  final hasil = await showDialog<bool>(
    context: context,
    builder: (konteks) => AlertDialog(
      title: Text(judul),
      content: pesan == null ? null : Text(pesan),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(konteks, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(konteks, true),
          child: Text(labelYa),
        ),
      ],
    ),
  );
  return hasil == true;
}
