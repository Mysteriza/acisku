import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/google_auth_service.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../shell/presentation/shell_utama.dart';
import 'lock_page.dart';
import 'login_page.dart';
import 'passphrase_page.dart';
import 'pin_setup_page.dart';

enum _Tahap { memeriksa, terkunci, login, buatPin, passphrase, siap }

/// Gerbang utama aplikasi.
///
/// Urutannya: kunci → login Google → PIN → aplikasi. Tidak ada splash, jadi
/// frame pertama yang terlihat pengguna adalah layar kunci.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate>
    with WidgetsBindingObserver {
  _Tahap _tahap = _Tahap.memeriksa;
  bool _pinAda = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _periksa();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _pinAda && mounted) {
      setState(() => _tahap = _Tahap.terkunci);
    }
  }

  Future<void> _periksa() async {
    _pinAda = await ref.read(pinHasherProvider).sudahDiatur();

    // Login Google bisa gagal karena OAuth belum dikonfigurasi. Kegagalan itu
    // tidak boleh membuat aplikasi berhenti di layar kosong.
    GoogleSignInAccount? akun;
    try {
      akun = await GoogleAuthService.instance.cobaMasukDiam();
    } on Object {
      akun = null;
    }

    if (!mounted) return;
    setState(() {
      if (_pinAda) {
        // Aplikasi sudah pernah disiapkan: cukup buka kunci. Layar login
        // Google tidak boleh muncul lagi di pembukaan berikutnya.
        _tahap = _Tahap.terkunci;
      } else if (akun != null) {
        // Sudah login tetapi setup belum tuntas: lanjutkan ke pembuatan PIN.
        _tahap = _Tahap.buatPin;
      } else {
        // Hanya di sinilah login Google diminta, yaitu setup pertama.
        _tahap = _Tahap.login;
      }
    });
  }

  /// Setelah PIN benar, aplikasi selalu langsung terbuka.
  ///
  /// Sesi Google tidak lagi menjadi syarat masuk. Kalau sesinya kedaluwarsa,
  /// pengguna tetap bisa memakai aplikasi dan login ulang dari Pengaturan saat
  /// ingin mencadangkan data.
  void _setelahTerbuka() {
    setState(() => _tahap = _Tahap.siap);
  }

  void _setelahMasuk() {
    setState(() => _tahap = _pinAda ? _Tahap.siap : _Tahap.buatPin);
  }

  void _setelahPin() {
    _pinAda = true;
    setState(() => _tahap = _Tahap.passphrase);
  }

  void _setelahPassphrase() {
    setState(() => _tahap = _Tahap.siap);
  }

  @override
  Widget build(BuildContext context) {
    return switch (_tahap) {
      _Tahap.memeriksa => const _SplashAwal(),
      _Tahap.terkunci => LockPage(onTerbuka: _setelahTerbuka),
      _Tahap.login => LoginPage(onMasuk: _setelahMasuk),
      _Tahap.buatPin => PinSetupPage(onSelesai: _setelahPin),
      _Tahap.passphrase => PassphrasePage(onSelesai: _setelahPassphrase),
      _Tahap.siap => const ShellUtama(),
    };
  }
}

/// Frame pertama saat sesi masih diperiksa.
///
/// Sebelumnya tahap ini memakai latar transparan, sehingga yang terlihat
/// adalah windowBackground tema gelap: layar hitam tanpa penjelasan. Sekarang
/// latar dan logo tampil langsung, jadi peralihan dari splash sistem mulus.
class _SplashAwal extends StatelessWidget {
  const _SplashAwal();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ColoredBox(
      color: tema.scaffoldBackgroundColor,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/branding/logo.png', width: 88, height: 88),
            const SizedBox(height: Spacing.md),
            Text(
              'Acisku',
              style: tema.textTheme.titleMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
