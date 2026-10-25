import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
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
    // Hanya status PIN yang dibaca di sini. Sengaja **tidak** ada panggilan
    // Google: pemulihan sesi otomatis memunculkan lembar "Signing you in"
    // milik Play Services di atas layar kunci, dan itu menunda pengguna
    // memasukkan PIN atau sidik jari.
    _pinAda = await ref.read(pinHasherProvider).sudahDiatur();

    if (!mounted) return;
    setState(() {
      // Aplikasi sudah pernah disiapkan: cukup buka kunci. Bila belum, inilah
      // satu-satunya tempat login Google diminta.
      _tahap = _pinAda ? _Tahap.terkunci : _Tahap.login;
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

/// Frame pertama saat status aplikasi masih dibaca.
///
/// Android 12+ tetap menampilkan splash sistem berisi ikon aplikasi sebelum
/// Flutter siap; splash itu tidak bisa dihilangkan. Karena itu frame pertama di
/// sini **meniru** tampilan tersebut: latar yang sama dan ikon bulat berukuran
/// sama, tanpa teks tambahan. Hasilnya pengguna melihat satu splash yang mulus,
/// bukan dua splash berbeda.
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
