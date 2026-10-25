import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/security/auto_lock.dart';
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

  /// Kapan pengguna meninggalkan aplikasi, dan timer kunci sesuai setelan
  /// "Kunci otomatis". Keduanya dipakai bersama: timer mengunci selama
  /// aplikasi masih di latar belakang, selisih waktu tetap jadi penentu saat
  /// aplikasi kembali (timer bisa dibekukan sistem saat proses di-freeze).
  DateTime? _keluarPada;
  Duration _jedaKunci = Duration.zero;
  Timer? _timerKunci;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _periksa();
  }

  @override
  void dispose() {
    _timerKunci?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Hanya berlaku selama aplikasi terbuka. Kalau tahapnya sudah `terkunci`,
    // jangan menyentuh apa pun: menetapkan ulang tahap yang sama akan membangun
    // LockPage baru, dan itu me-reset hitungan percobaan sidik jari sehingga
    // dialognya diminta berulang tanpa henti.
    if (!_pinAda || !mounted || _tahap != _Tahap.siap) return;

    switch (state) {
      case AppLifecycleState.paused:
        _keluarPada = DateTime.now();
        _timerKunci?.cancel();
        unawaited(_jadwalkanKunci());
      case AppLifecycleState.resumed:
        _timerKunci?.cancel();
        unawaited(_saatKembali());
      default:
        break;
    }
  }

  /// Setelan "Kunci otomatis" dibaca saat dibutuhkan, jadi perubahan di
  /// Pengaturan langsung berlaku tanpa perlu membuka ulang aplikasi.
  Future<Duration> _bacaJeda() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    return Duration(seconds: await repo.autoLockDetik());
  }

  Future<void> _jadwalkanKunci() async {
    // Penanda waktu ini yang membedakan sesi keluar yang masih berlaku dari
    // yang sudah selesai: pengguna bisa kembali sebelum setelan selesai dibaca.
    final keluar = _keluarPada;
    final jeda = await _bacaJeda();
    _jedaKunci = jeda;
    if (!mounted || keluar == null || keluar != _keluarPada) return;

    if (jeda <= Duration.zero) {
      _kunciSekarang();
      return;
    }
    _timerKunci = Timer(jeda, () {
      if (_keluarPada != keluar) return;
      _kunciSekarang();
    });
  }

  Future<void> _saatKembali() async {
    final keluar = _keluarPada;
    _keluarPada = null;
    if (keluar == null || !mounted) return;

    final jeda = _jedaKunci > Duration.zero ? _jedaKunci : await _bacaJeda();
    if (!mounted || _tahap != _Tahap.siap) return;

    if (perluKunciUlang(
      jeda: jeda,
      keluarPada: keluar,
      kembaliPada: DateTime.now(),
    )) {
      _kunciSekarang();
    }
  }

  void _kunciSekarang() {
    if (!mounted || _tahap != _Tahap.siap) return;
    setState(() => _tahap = _Tahap.terkunci);
  }

  /// Status PIN bisa berubah dari Pengaturan (ganti atau matikan). Tanpa ini,
  /// sesi yang sedang berjalan masih menganggap PIN ada — padahal sudah
  /// dimatikan — sehingga kunci otomatis ikut berperilaku salah.
  Future<void> _muatStatusPin() async {
    final ada = await ref.read(pinHasherProvider).sudahDiatur();
    if (!mounted) return;
    _pinAda = ada;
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
    ref.listen(pembaruanKeamananProvider, (_, _) => _muatStatusPin());

    return switch (_tahap) {
      _Tahap.terkunci => LockPage(onTerbuka: _setelahTerbuka),
      _Tahap.buatPin => PinSetupPage(onSelesai: _setelahPin),
      _Tahap.cadangan => TokenCadanganPage(onSelesai: _setelahCadangan),
      _Tahap.siap => const ShellUtama(),
    };
  }
}
