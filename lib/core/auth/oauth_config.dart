/// Konfigurasi OAuth yang harus diisi dari Google Cloud Console.
///
/// `google_sign_in` 7.x di Android menuntut `serverClientId`, yaitu OAuth
/// Client ID bertipe **Web application** dari proyek yang sama dengan client
/// Android. Tanpa ini, login gagal dengan `clientConfigurationError`.
///
/// Nilai ini BUKAN rahasia: client ID Web memang dirancang publik dan hanya
/// dipakai sebagai audiens token. Client *secret* tidak pernah dipakai di
/// aplikasi mobile.
///
/// Cara mengisi: lihat README bagian "Konfigurasi OAuth".
abstract final class OAuthConfig {
  /// Contoh bentuk: `123456789012-abcdefg.apps.googleusercontent.com`
  static const String serverClientId =
      '832936980681-lmo8ja5ahtan89e67pjmvpe91pfafi8i.apps.googleusercontent.com';

  static bool get terkonfigurasi => serverClientId.trim().isNotEmpty;
}
