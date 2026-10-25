import 'dart:async';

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
    // Status PIN dibaca lebih dulu supaya layar kunci tampil secepat mungkin.
    _pinAda = await ref.read(pinHasherProvider).sudahDiatur();

    if (!mounted) return;
    setState(() {
      // Aplikasi sudah pernah disiapkan: cukup buka kunci. Bila belum, inilah
      // satu-satunya tempat login Google diminta.
      _tahap = _pinAda ? _Tahap.terkunci : _Tahap.login;
    });

    // Sesi Google dipulihkan di latar belakang karena dibutuhkan cadangan
    // otomatis. Android menampilkan lembar "Signing you in" milik Play
    // Services; itu diterima demi backup yang selalu aktif.
    unawaited(_pulihkanSesi());
  }

  Future<void> _pulihkanSesi() async {
    GoogleSignInAccount? akun;
    try {
      akun = await GoogleAuthService.instance.cobaMasukDiam();
    } on Object {
      // OAuth belum dikonfigurasi atau layanan Google tidak siap; abaikan.
      return;
    }

    if (!mounted || akun == null) return;
    setState(() {
      // Sudah login tetapi PIN belum dibuat: lanjutkan setup, bukan login ulang.
      if (_tahap == _Tahap.login) _tahap = _Tahap.buatPin;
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
