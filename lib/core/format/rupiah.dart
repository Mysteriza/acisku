import 'package:intl/intl.dart';

final NumberFormat _pemisahRibuan = NumberFormat.decimalPattern('id_ID');

/// Nominal Rupiah tanpa desimal.
///
/// `1000000` menjadi `Rp1.000.000`, `-25000` menjadi `-Rp25.000`.
String formatRupiah(int nilai, {bool denganSimbol = true}) {
  final teks = _pemisahRibuan.format(nilai.abs());
  final inti = denganSimbol ? 'Rp$teks' : teks;
  return nilai < 0 ? '-$inti' : inti;
}

/// Mengubah teks bebas menjadi nominal.
///
/// Menerima `Rp 1.000.000`, `1.000.000`, maupun `1000000`. Mengembalikan
/// `null` bila tidak ada digit sama sekali.
int? parseRupiah(String teks) {
  final bersih = teks.replaceAll(RegExp(r'[^0-9-]'), '');
  if (bersih.isEmpty || bersih == '-' || bersih == '--') return null;
  return int.tryParse(bersih);
}

/// Nominal bertanda untuk daftar transaksi: `+Rp25.000`, `-Rp9.500`.
String formatRupiahBertanda(int nilai, {required bool pemasukan}) {
  final tanda = pemasukan ? '+' : '-';
  return '$tanda${formatRupiah(nilai.abs())}';
}
