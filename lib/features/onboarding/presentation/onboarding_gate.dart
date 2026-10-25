import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/google_auth_service.dart';
import '../../../core/providers.dart';
import '../../shell/presentation/shell_utama.dart';
import 'lock_page.dart';
import 'login_page.dart';
import 'passphrase_page.dart';
import 'pin_setup_page.dart';

enum _Tahap { memeriksa, terkunci, login, buatPin, passphrase, siap }

/// Gerbang utama aplikasi.
///
/// Urutannya: splash → login Google (bila perlu) → PIN → aplikasi. Splash
/// sengaja ditahan sampai pemulihan sesi Google selesai, karena lembar
/// "Signing you in" milik Play Services akan menimpa apa pun yang tampil di
/// bawahnya.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate>
    with WidgetsBindingObserver {
  /// Batas waktu pemulihan sesi Google selama splash. Tanpa batas ini,
  /// aplikasi bisa tertahan di splash bila layanan Google tidak merespons.
  static const Duration _batasSesi = Duration(seconds: 8);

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
    // Hanya kunci ulang bila aplikasi sedang terbuka. Kalau tahapnya sudah
    // `terkunci`, jangan menyentuh apa pun: menetapkan ulang tahap yang sama
    // akan membangun LockPage baru, dan itu me-reset hitungan percobaan
    // sidik jari sehingga dialognya diminta berulang tanpa henti.
    if (state == AppLifecycleState.paused &&
        _pinAda &&
        mounted &&
        _tahap == _Tahap.siap) {
      setState(() => _tahap = _Tahap.terkunci);
    }
  }

  Future<void> _periksa() async {
    final pinAda = await ref.read(pinHasherProvider).sudahDiatur();
    _pinAda = pinAda;

    // Pemulihan sesi Google dijalankan **selama splash**. Lembar "Signing you
    // in" milik Play Services muncul di sini, bukan di atas layar kunci, jadi
    // dialog sidik jari tidak lagi tersela atau muncul dua kali.
    final akun = await _pulihkanSesi();

    if (!mounted) return;
    setState(() {
      if (_pinAda) {
        // Sudah pernah disiapkan: langsung ke layar kunci, yang akan meminta
        // sidik jari sekali secara otomatis.
        _tahap = _Tahap.terkunci;
      } else if (akun != null) {
        // Sudah login tetapi PIN belum dibuat: lanjutkan setup.
        _tahap = _Tahap.buatPin;
      } else {
        // Setup pertama: inilah satu-satunya tempat login diminta.
        _tahap = _Tahap.login;
      }
    });
  }

  /// Memulihkan sesi Google; `null` bila gagal atau melewati [_batasSesi].
  Future<GoogleSignInAccount?> _pulihkanSesi() async {
    try {
      return await GoogleAuthService.instance.cobaMasukDiam().timeout(
        _batasSesi,
        onTimeout: () => null,
      );
    } on Object {
      // OAuth belum dikonfigurasi atau layanan Google tidak siap; aplikasi
      // tetap harus terbuka.
      return null;
    }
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

/// Splash selama status aplikasi dan sesi Google diperiksa.
///
/// Digambar menyerupai splash sistem (ikon bulat berukuran sama, latar sama,
/// tanpa teks) supaya peralihan dari splash Android 12+ tidak terlihat sebagai
/// splash kedua. Selama layar ini tampil, lembar "Signing you in" milik Google
/// bisa muncul dan menutup dirinya sendiri.
class _SplashAwal extends StatelessWidget {
  const _SplashAwal();

  /// Android 12+ menggambar ikon splash sekitar 192 dp.
  static const double _ukuranIkon = 192;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ColoredBox(
      color: tema.scaffoldBackgroundColor,
      child: Center(
        child: SizedBox(
          width: _ukuranIkon,
          height: _ukuranIkon,
          child: ClipOval(
            child: Transform.scale(
              // logo.png menyisakan margin putih lebih lebar daripada ikon
              // adaptive, jadi artwork-nya dibesarkan sedikit agar besar yang
              // terlihat sama dengan gambar milik sistem.
              scale: 1.33,
              child: Image.asset(
                'assets/branding/logo.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
