import '../db/tables.dart';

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
