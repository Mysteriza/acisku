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
