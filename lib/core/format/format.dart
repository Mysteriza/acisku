import 'package:intl/intl.dart';

import '../db/tables.dart';

/// Kode HEX `#RRGGBB` dari warna yang disimpan sebagai integer ARGB.
///
/// Dipakai dompet dan kategori supaya ringkasan warna di formulir selalu
/// berbentuk sama.
String heksWarna(int warna) {
  final rgb = warna & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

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

/// Semua tanggal Acisku memakai locale Indonesia. `initializeDateFormatting`
/// harus dipanggil sekali di `main()` sebelum formatter ini dipakai.
const String kLocaleId = 'id_ID';

/// `25 Oktober 2026`
String formatTanggalPanjang(DateTime waktu) =>
    DateFormat('d MMMM yyyy', kLocaleId).format(waktu);

/// `25 Okt`
String formatTanggalPendek(DateTime waktu) =>
    DateFormat('d MMM', kLocaleId).format(waktu);

/// `14.05`, format 24 jam dengan pemisah titik.
String formatJam(DateTime waktu) =>
    DateFormat('HH.mm', kLocaleId).format(waktu);

/// `Sabtu, 25 Oktober 2026`
String formatTanggalLengkap(DateTime waktu) =>
    DateFormat('EEEE, d MMMM yyyy', kLocaleId).format(waktu);

/// Awal hari lokal.
DateTime awalHari(DateTime waktu) =>
    DateTime(waktu.year, waktu.month, waktu.day);

/// Akhir hari lokal, inklusif sampai milidetik terakhir.
DateTime akhirHari(DateTime waktu) =>
    DateTime(waktu.year, waktu.month, waktu.day, 23, 59, 59, 999);

/// Jarak hari kalender antara dua waktu, mengabaikan jam.
int selisihHari(DateTime dari, DateTime ke) =>
    awalHari(ke).difference(awalHari(dari)).inDays;

/// Label hari untuk kepala daftar: `Hari ini`, `Kemarin`, atau tanggal lengkap.
String labelHari(DateTime waktu, {DateTime? sekarang}) {
  final acuan = sekarang ?? DateTime.now();
  final jarak = selisihHari(waktu, acuan);
  return switch (jarak) {
    0 => 'Hari ini',
    1 => 'Kemarin',
    2 => 'Kemarin lusa',
    _ => formatTanggalLengkap(waktu),
  };
}

/// Nama jenis dompet untuk ditampilkan. Nilai yang disimpan di database tetap
/// kode pendek (`ewallet`), jadi label tidak ikut berubah walau teks UI diubah.
const Map<String, String> labelTipeDompet = {
  TipeDompet.tunai: 'Tunai',
  TipeDompet.bank: 'Bank',
  TipeDompet.ewallet: 'E-Wallet',
  TipeDompet.lainnya: 'Lainnya',
};

/// Label jenis dompet; nilai tak dikenal dikembalikan apa adanya supaya data
/// lama tetap terbaca.
String labelTipe(String tipe) => labelTipeDompet[tipe] ?? tipe;
