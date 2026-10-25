import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/google_auth_service.dart';
import '../../../core/providers.dart';
import '../../shell/presentation/shell_utama.dart';
import 'lock_page.dart';
import 'login_page.dart';
import 'pin_setup_page.dart';

enum _Tahap { memeriksa, terkunci, login, buatPin, siap }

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
        _tahap = _Tahap.terkunci;
      } else if (akun != null) {
        _tahap = _Tahap.siap;
      } else {
        _tahap = _Tahap.login;
      }
    });
  }

  void _setelahTerbuka() {
    setState(() {
      _tahap = GoogleAuthService.instance.sudahMasuk
          ? _Tahap.siap
          : _Tahap.login;
    });
  }

  void _setelahMasuk() {
    setState(() => _tahap = _pinAda ? _Tahap.siap : _Tahap.buatPin);
  }

  void _setelahPin() {
    _pinAda = true;
    setState(() => _tahap = _Tahap.siap);
  }

  @override
  Widget build(BuildContext context) {
    return switch (_tahap) {
      _Tahap.memeriksa => const ColoredBox(color: Colors.transparent),
      _Tahap.terkunci => LockPage(onTerbuka: _setelahTerbuka),
      _Tahap.login => LoginPage(onMasuk: _setelahMasuk),
      _Tahap.buatPin => PinSetupPage(onSelesai: _setelahPin),
      _Tahap.siap => const ShellUtama(),
    };
  }
}
