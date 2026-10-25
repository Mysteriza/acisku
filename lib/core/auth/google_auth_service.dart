import 'package:google_sign_in/google_sign_in.dart';

import 'oauth_config.dart';

/// Terjadi ketika konfigurasi OAuth belum lengkap di sisi aplikasi.
///
/// Dipisahkan dari `GoogleSignInException` supaya pesannya bisa menunjuk
/// langkah perbaikan yang tepat, bukan "login gagal" yang tidak berguna.
class OAuthConfigException implements Exception {
  const OAuthConfigException(this.pesan);

  final String pesan;

  @override
  String toString() => pesan;
}

/// Login Google dengan scope Drive `appDataFolder`.
///
/// Client ID tidak ditulis di kode. Android mengambil konfigurasi OAuth dari
/// paket aplikasi + SHA-1 sertifikat yang didaftarkan di Google Cloud Console.
class GoogleAuthService {
  GoogleAuthService._();

  static final GoogleAuthService instance = GoogleAuthService._();

  static const List<String> scopeDrive = [
    'email',
    'profile',
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  final GoogleSignIn _masuk = GoogleSignIn.instance;
  GoogleSignInAccount? _akun;
  bool _siap = false;

  /// Akun aktif, atau `null` bila belum login. Versi 7 tidak lagi menyediakan
  /// `currentUser`, jadi akun disimpan sendiri.
  GoogleSignInAccount? get akun => _akun;
  String? get email => _akun?.email;
  String? get nama => _akun?.displayName;
  String? get fotoUrl => _akun?.photoUrl;
  bool get sudahMasuk => _akun != null;

  Future<void> siapkan() async {
    if (_siap) return;
    if (!OAuthConfig.terkonfigurasi) {
      throw const OAuthConfigException(
        'serverClientId belum diisi. Buat OAuth Client ID bertipe '
        'Web application, lalu tempel di lib/core/auth/oauth_config.dart.',
      );
    }
    await _masuk.initialize(serverClientId: OAuthConfig.serverClientId);
    _siap = true;
  }

  /// Memulihkan sesi sebelumnya tanpa menampilkan pemilih akun.
  ///
  /// Android tetap menampilkan lembar "Signing you in" milik Play Services
  /// sesaat; itu diterima karena sesi diperlukan agar cadangan otomatis bisa
  /// berjalan tanpa meminta login ulang.
  Future<GoogleSignInAccount?> cobaMasukDiam() async {
    await siapkan();
    try {
      _akun = await _masuk.attemptLightweightAuthentication();
      return _akun;
    } on GoogleSignInException {
      _akun = null;
      return null;
    }
  }

  /// Menampilkan pemilih akun Google.
  Future<GoogleSignInAccount> masuk() async {
    await siapkan();
    _akun = await _masuk.authenticate();
    return _akun!;
  }

  /// Token akses untuk Drive bila izin sudah pernah diberikan.
  Future<String?> tokenAkses() async {
    final akun = _akun;
    if (akun == null) return null;
    final otorisasi = await akun.authorizationClient.authorizationForScopes(
      scopeDrive,
    );
    return otorisasi?.accessToken;
  }

  /// Meminta izin Drive secara eksplisit. Harus dipicu dari aksi pengguna.
  Future<String?> mintaTokenAkses() async {
    final akun = _akun;
    if (akun == null) return null;
    final otorisasi = await akun.authorizationClient.authorizeScopes(
      scopeDrive,
    );
    return otorisasi.accessToken;
  }

  Future<void> keluar() async {
    await siapkan();
    await _masuk.signOut();
    _akun = null;
  }

  /// Google menolak karena package atau SHA-1 tidak terdaftar di console
  /// (kode 28444). Kasus ini butuh sidik jari APK, bukan sekadar coba lagi.
  static bool galatKonfigurasi(Object galat) => '$galat'.contains('28444');

  /// Pesan Indonesia untuk kegagalan login.
  static String pesanGalat(Object galat) {
    if (galat is OAuthConfigException) return galat.pesan;
    if (galat is GoogleSignInException) {
      return switch (galat.code) {
        GoogleSignInExceptionCode.canceled => 'Login dibatalkan.',
        GoogleSignInExceptionCode.clientConfigurationError =>
          'Konfigurasi OAuth belum cocok. Periksa package name, SHA-1, dan '
              'serverClientId. Bila client ID baru dibuat, tunggu beberapa '
              'menit lalu coba lagi.',
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Konfigurasi penyedia Google bermasalah.',
        GoogleSignInExceptionCode.uiUnavailable =>
          'Jendela login tidak tersedia. Coba lagi.',
        GoogleSignInExceptionCode.userMismatch =>
          'Akun berbeda dari sesi sebelumnya. Keluar dulu, lalu masuk lagi.',
        _ => 'Login Google gagal. Coba lagi.',
      };
    }
    return 'Login Google gagal. Coba lagi.';
  }
}
