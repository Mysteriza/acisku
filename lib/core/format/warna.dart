/// Kode HEX `#RRGGBB` dari warna yang disimpan sebagai integer ARGB.
///
/// Dipakai dompet dan kategori supaya ringkasan warna di formulir selalu
/// berbentuk sama.
String heksWarna(int warna) {
  final rgb = warna & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
