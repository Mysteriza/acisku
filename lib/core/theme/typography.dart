import 'package:material_ui/material_ui.dart';

/// Satu keluarga huruf untuk seluruh aplikasi.
const String kFontFamily = 'PlusJakartaSans';

/// Skala tipografi dari `DESIGN.md`.
TextTheme buildTextTheme({required Color tinta, required Color tintaRedup}) {
  TextStyle dasar({
    required double ukuran,
    required FontWeight berat,
    Color? warna,
    double? tinggiBaris,
    double? spasiHuruf,
  }) {
    return TextStyle(
      fontFamily: kFontFamily,
      fontSize: ukuran,
      fontWeight: berat,
      color: warna ?? tinta,
      height: tinggiBaris,
      letterSpacing: spasiHuruf,
    );
  }

  return TextTheme(
    // Saldo utama di kartu beranda.
    displayLarge: dasar(
      ukuran: 34,
      berat: FontWeight.w700,
      tinggiBaris: 1.15,
      spasiHuruf: -0.6,
    ).tabular,
    // Nominal di kartu ringkasan dan baris transaksi.
    titleLarge: dasar(
      ukuran: 22,
      berat: FontWeight.w700,
      spasiHuruf: -0.3,
    ).tabular,
    // Judul layar.
    headlineSmall: dasar(ukuran: 24, berat: FontWeight.w700, spasiHuruf: -0.4),
    // Judul seksi.
    titleMedium: dasar(ukuran: 15, berat: FontWeight.w600),
    // Isi.
    bodyMedium: dasar(ukuran: 15, berat: FontWeight.w400, tinggiBaris: 1.45),
    // Nominal pada daftar (pengeluaran terbesar, baris transaksi).
    bodyLarge: dasar(ukuran: 16, berat: FontWeight.w400, tinggiBaris: 1.4),
    bodySmall: dasar(ukuran: 12, berat: FontWeight.w400, warna: tintaRedup),
    // Label dan keterangan.
    labelMedium: dasar(ukuran: 13, berat: FontWeight.w500, warna: tintaRedup),
    // Tombol.
    labelLarge: dasar(ukuran: 15, berat: FontWeight.w600),
  );
}

extension TabularNums on TextStyle {
  /// Angka rata kolom. Dipakai setiap kali nominal ditampilkan.
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
