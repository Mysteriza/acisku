import 'package:flutter/services.dart';

/// Membaca identitas penandatangan APK.
///
/// OAuth Google Android mencocokkan `package name` + `SHA-1` sertifikat. Bila
/// keduanya tidak sama dengan yang terdaftar di Google Cloud Console, login
/// gagal dengan kode 28444. Aplikasi menampilkan angka ini supaya pengguna
/// bisa menyalinnya tanpa perlu `keytool`.
class DiagnostikService {
  const DiagnostikService._();

  static const MethodChannel _kanal = MethodChannel('acisku/diagnostik');

  static Future<SidikJari?> sidikJari() async {
    try {
      final hasil = await _kanal.invokeMapMethod<String, String>('sidikJari');
      if (hasil == null) return null;
      return SidikJari(
        paket: hasil['paket'] ?? '',
        sha1: hasil['sha1'] ?? '',
        sha256: hasil['sha256'] ?? '',
        versi: hasil['versi'] ?? '',
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

class SidikJari {
  const SidikJari({
    required this.paket,
    required this.sha1,
    required this.sha256,
    required this.versi,
  });

  final String paket;
  final String sha1;
  final String sha256;
  final String versi;
}
