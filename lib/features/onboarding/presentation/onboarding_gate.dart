import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../shell/presentation/shell_utama.dart';
import 'lock_page.dart';
import 'pin_setup_page.dart';
import 'token_page.dart';

enum _Tahap { terkunci, buatPin, cadangan, siap }

/// Gerbang utama aplikasi.
///
/// Urutannya: kunci (PIN atau sidik jari) → aplikasi. Tidak ada splash dan
/// tidak ada login akun: layar pertama yang digambar adalah layar kunci, jadi
/// tidak ada tahap "memeriksa" yang bisa tertahan.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate>
    with WidgetsBindingObserver {
  /// Layar kunci dipakai sebagai tahap awal. Pada pemasangan baru, PIN belum
  /// ada sehingga tahap berpindah ke pembuatan PIN dalam satu putaran.
  _Tahap _tahap = _Tahap.terkunci;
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

    final selesai = await ref
        .read(settingsRepositoryProvider.future)
        .then((repo) => repo.onboardingSelesai());

    if (!mounted) return;
    // Sudah punya PIN: tahap awal (layar kunci) sudah benar. Belum punya PIN
    // dan onboarding belum tuntas: pemasangan baru, langsung ke pembuatan PIN.
    // Onboarding yang sudah tuntas tanpa PIN (PIN dilewati) membuka aplikasi
    // langsung, karena tidak ada kunci yang perlu dibuka.
    if (!pinAda && !selesai) {
      setState(() => _tahap = _Tahap.buatPin);
    } else if (!pinAda) {
      setState(() => _tahap = _Tahap.siap);
    }
  }

  void _setelahTerbuka() {
    setState(() => _tahap = _Tahap.siap);
  }

  void _setelahPin() {
    _pinAda = true;
    // Langkah cadangan opsional: pengguna boleh melewatinya.
    setState(() => _tahap = _Tahap.cadangan);
  }

  /// Dipanggil setelah pemulihan berhasil maupun saat langkah cadangan
  /// dilewati, jadi onboarding tidak pernah tertahan di sini.
  Future<void> _setelahCadangan() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setOnboardingSelesai(true);
    if (mounted) setState(() => _tahap = _Tahap.siap);
  }

  @override
  Widget build(BuildContext context) {
    return switch (_tahap) {
      _Tahap.terkunci => LockPage(onTerbuka: _setelahTerbuka),
      _Tahap.buatPin => PinSetupPage(onSelesai: _setelahPin),
      _Tahap.cadangan => TokenCadanganPage(onSelesai: _setelahCadangan),
      _Tahap.siap => const ShellUtama(),
    };
  }
}
