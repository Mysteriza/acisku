import 'package:material_ui/material_ui.dart';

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
