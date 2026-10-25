/// Konfigurasi Google AI (Gemini).
///
/// Model dipilih agar biaya dan latensi rendah, tetapi tetap mendukung
/// structured output yang dipakai ekstraksi input suara dan ringkasan keuangan.
abstract final class GeminiConfig {
  /// Gemini 3.5 Flash-Lite, kode model stabil per Oktober 2026.
  static const String model = 'gemini-3.5-flash-lite';

  static const String dasar = 'https://generativelanguage.googleapis.com/v1beta';

  /// Nama model yang bisa dipilih pengguna di Pengaturan.
  static const Map<String, String> modelTersedia = {
    'gemini-3.5-flash-lite': 'Gemini 3.5 Flash-Lite (disarankan)',
    'gemini-3.8-flash': 'Gemini 3.8 Flash',
  };

  static const Duration batasWaktu = Duration(seconds: 30);

  static Uri endpoint([String namaModel = model]) => Uri.parse(
        '$dasar/models/$namaModel:generateContent',
      );

  /// Pesan galat berbahasa Indonesia untuk kode status HTTP.
  static String pesanGalat(int status) {
    return switch (status) {
      400 => 'Permintaan tidak valid. Coba ubah pertanyaan Anda.',
      401 || 403 => 'API key tidak valid atau tidak punya akses.',
      404 => 'Model tidak tersedia untuk API key ini.',
      429 => 'Kuota AI habis. Coba lagi nanti.',
      >= 500 => 'Layanan AI sedang bermasalah. Coba lagi.',
      _ => 'Permintaan gagal ($status). Coba lagi.',
    };
  }
}
