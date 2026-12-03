import 'package:material_ui/material_ui.dart';

import 'metrics.dart';

/// Tema terang Acisku.
ThemeData buildLightTheme() {
  const tinta = AciskuPalette.tinta;
  const tintaRedup = AciskuPalette.tintaRedup;

  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AciskuPalette.hijauTua,
    onPrimary: Colors.white,
    primaryContainer: AciskuPalette.permukaanTinggi,
    onPrimaryContainer: AciskuPalette.hijauTua,
    secondary: AciskuPalette.hijau,
    onSecondary: Colors.white,
    secondaryContainer: AciskuPalette.permukaanTinggi,
    onSecondaryContainer: tinta,
    error: AciskuPalette.bahaya,
    onError: Colors.white,
    surface: AciskuPalette.latar,
    onSurface: tinta,
    surfaceContainerLowest: AciskuPalette.latar,
    surfaceContainerLow: AciskuPalette.permukaan,
    surfaceContainer: AciskuPalette.permukaan,
    surfaceContainerHigh: AciskuPalette.permukaanTinggi,
    surfaceContainerHighest: AciskuPalette.permukaanTinggi,
    onSurfaceVariant: tintaRedup,
    outline: AciskuPalette.garis,
    outlineVariant: AciskuPalette.garis,
  );

  return _base(
    scheme: scheme,
    tinta: tinta,
    tintaRedup: tintaRedup,
    latar: AciskuPalette.latar,
    permukaan: AciskuPalette.permukaan,
    garis: AciskuPalette.garis,
    aksen: AciskuPalette.hijauTua,
    onAksen: Colors.white,
  );
}

/// Tema gelap Acisku.
ThemeData buildDarkTheme() {
  const tinta = AciskuPalette.tintaGelap;
  const tintaRedup = AciskuPalette.tintaRedupGelap;

  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AciskuPalette.hijauGelap,
    onPrimary: AciskuPalette.latarGelap,
    primaryContainer: AciskuPalette.permukaanTinggiGelap,
    onPrimaryContainer: tinta,
    secondary: AciskuPalette.hijauGelap,
    onSecondary: AciskuPalette.latarGelap,
    secondaryContainer: AciskuPalette.permukaanTinggiGelap,
    onSecondaryContainer: tinta,
    error: AciskuPalette.tanahLiatGelap,
    onError: AciskuPalette.latarGelap,
    surface: AciskuPalette.latarGelap,
    onSurface: tinta,
    surfaceContainerLowest: AciskuPalette.latarGelap,
    surfaceContainerLow: AciskuPalette.permukaanGelap,
    surfaceContainer: AciskuPalette.permukaanGelap,
    surfaceContainerHigh: AciskuPalette.permukaanTinggiGelap,
    surfaceContainerHighest: AciskuPalette.permukaanTinggiGelap,
    onSurfaceVariant: tintaRedup,
    outline: AciskuPalette.garisGelap,
    outlineVariant: AciskuPalette.garisGelap,
  );

  return _base(
    scheme: scheme,
    tinta: tinta,
    tintaRedup: tintaRedup,
    latar: AciskuPalette.latarGelap,
    permukaan: AciskuPalette.permukaanGelap,
    garis: AciskuPalette.garisGelap,
    aksen: AciskuPalette.hijauGelap,
    onAksen: AciskuPalette.latarGelap,
  );
}

ThemeData _base({
  required ColorScheme scheme,
  required Color tinta,
  required Color tintaRedup,
  required Color latar,
  required Color permukaan,
  required Color garis,
  required Color aksen,
  required Color onAksen,
}) {
  final sudutKontrol = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.kontrol),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: latar,
    splashColor: tinta.withValues(alpha: 0.10),
    highlightColor: Colors.transparent,
    hoverColor: tinta.withValues(alpha: 0.04),
    textTheme: buildTextTheme(tinta: tinta, tintaRedup: tintaRedup),
    // Kedalaman dibangun dari garis dan warna permukaan, bukan bayangan.
    cardTheme: CardThemeData(
      elevation: 0,
      color: permukaan,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.kartu),
        side: BorderSide(color: garis),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: latar,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: buildTextTheme(
        tinta: tinta,
        tintaRedup: tintaRedup,
      ).headlineSmall,
    ),
    dividerTheme: DividerThemeData(color: garis, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: aksen,
        foregroundColor: onAksen,
        minimumSize: const Size.fromHeight(Spacing.targetSentuh),
        textStyle: buildTextTheme(
          tinta: tinta,
          tintaRedup: tintaRedup,
        ).labelLarge,
        shape: sudutKontrol,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: tinta,
        side: BorderSide(color: garis),
        minimumSize: const Size.fromHeight(Spacing.targetSentuh),
        shape: sudutKontrol,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: aksen),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: permukaan,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.kontrol),
        borderSide: BorderSide(color: garis),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.kontrol),
        borderSide: BorderSide(color: garis),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.kontrol),
        borderSide: BorderSide(color: aksen, width: 2),
      ),
      hintStyle: TextStyle(color: tintaRedup, fontFamily: kFontFamily),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: tinta,
      contentTextStyle: TextStyle(
        color: latar,
        fontFamily: kFontFamily,
        fontSize: 14,
      ),
      shape: sudutKontrol,
    ),
    // Lembar bawah harus punya permukaan sendiri. Sebelumnya latarnya
    // transparan, sehingga isi lembar tampak menumpuk di atas halaman di
    // belakangnya.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: permukaan,
      modalBackgroundColor: permukaan,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: tinta.withValues(alpha: 0.42),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.sheet),
        ),
        side: BorderSide(color: garis),
      ),
    ),
    // InkSparkle terbaca sebagai kilatan putih terang di atas permukaan gelap,
    // jadi diganti ripple yang memakai warna tinta tema.
    splashFactory: InkRipple.splashFactory,
  );
}

/// Warna Acisku, disalin persis dari `DESIGN.md`.
///
/// Nilai di sini sudah diuji kontrasnya. Mengubah satu hex tanpa menghitung
/// ulang kontras akan merusak keterbacaan.
abstract final class AciskuPalette {
  // Tema terang
  static const Color latar = Color(0xFFFBF8F2);
  static const Color permukaan = Color(0xFFF5F0E6);
  static const Color permukaanTinggi = Color(0xFFEDE6D8);
  static const Color garis = Color(0xFFDED6C6);
  static const Color tinta = Color(0xFF121A16);
  static const Color tintaRedup = Color(0xFF5C6A62);
  static const Color hijauTua = Color(0xFF17513C);
  static const Color hijau = Color(0xFF1E6B4E);
  static const Color hijauTerang = Color(0xFF2A8462);
  static const Color tanahLiat = Color(0xFFB4553C);
  static const Color bahaya = Color(0xFFA93B32);

  // Tema gelap: netral abu-abu. Hijau hanya dipakai sebagai aksen tipis,
  // supaya tidak ada nuansa neon di layar gelap.
  static const Color latarGelap = Color(0xFF121316);
  static const Color permukaanGelap = Color(0xFF1A1C20);
  static const Color permukaanTinggiGelap = Color(0xFF23262B);
  static const Color garisGelap = Color(0xFF2E3238);
  static const Color tintaGelap = Color(0xFFE8E9EB);
  static const Color tintaRedupGelap = Color(0xFFA0A4AB);
  static const Color hijauGelap = Color(0xFF8FB59A);
  static const Color tanahLiatGelap = Color(0xFFE0A18F);
}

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
