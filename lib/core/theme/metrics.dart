/// Token angka untuk tata letak dan gerak, mengikuti `DESIGN.md`.
abstract final class Spacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Jarak aman minimum untuk target sentuh.
  static const double targetSentuh = 48;
}

abstract final class Radii {
  static const double kecil = 8;
  static const double kontrol = 12;
  static const double kartu = 16;
  static const double sheet = 20;
  static const double tombolTengah = 28;
}

/// Geometri tombol tambah di bilah navigasi.
///
/// Dipakai bersama oleh bilah navigasi, takiknya, dan halaman yang punya kolom
/// input menempel di bawah — supaya tidak ada konten yang tertutup tombol.
abstract final class TombolTambah {
  static const double diameter = 68;

  /// Jarak pusat tombol dari tepi atas bilah; positif berarti turun.
  static const double turun = 10;

  /// Ruang bebas antara tepi tombol dan tepi takik.
  static const double marginTakik = 8;

  /// Ruang yang harus disisakan konten agar tidak tertutup tombol.
  ///
  /// Dihitung dari kasus terburuk: tombol tepat berada di tepi atas bilah
  /// navigasi (tanpa jarak turun), ditambah jarak aman. Dengan begitu konten
  /// tetap aman walau posisi tombol diatur ulang.
  static const double ruangKonten = diameter / 2 + Spacing.sm;
}

abstract final class Motion {
  static const Duration tekan = Duration(milliseconds: 90);
  static const Duration standar = Duration(milliseconds: 220);
  static const Duration halaman = Duration(milliseconds: 300);
  static const Duration sheet = Duration(milliseconds: 260);
  static const Duration angka = Duration(milliseconds: 400);
  static const Duration stagger = Duration(milliseconds: 30);

  /// Batas item yang dianimasikan saat daftar pertama kali muncul.
  static const int staggerMaksItem = 8;
}
