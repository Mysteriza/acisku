import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/security/auto_lock.dart';
import '../../../core/settings/preferensi_runtime.dart';
import '../../shell/presentation/shell_utama.dart';
import 'izin_page.dart';
import 'lock_page.dart';
import 'pin_setup_page.dart';
import 'token_page.dart';

enum _Tahap { memuat, terkunci, buatPin, izin, cadangan, siap }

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
  /// Layar pertama adalah tahap netral, bukan layar kunci. Status PIN baru
  /// diketahui setelah penyimpanan aman dibaca; kalau layar kunci digambar
  /// lebih dulu, pemasangan baru sempat melihat halaman kunci sepersekian
  /// detik sebelum dilempar ke pembuatan PIN.
  _Tahap _tahap = _Tahap.memuat;
  bool _pinAda = false;

  /// Status onboarding dan izin dibaca sekali saat pembukaan, lalu dipakai
  /// untuk memutuskan tahap setelah layar kunci terbuka.
  bool _onboardingSelesai = false;
  bool _izinBelumDiminta = false;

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
    // Tutup setiap halaman yang menumpuk di atas Beranda. Layar kunci
    // menggantikan isi Beranda saja, sedangkan formulir dan halaman lain
    // berada di atasnya pada navigator akar — tanpa ini layar kunci bisa
    // tertutup halaman yang masih terbuka.
    ref.read(navigatorKeyProvider).currentState?.popUntil((r) => r.isFirst);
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

    final repo = await ref.read(settingsRepositoryProvider.future);
    _onboardingSelesai = await repo.onboardingSelesai();
    _izinBelumDiminta = !await repo.izinDiminta();

    // Tema tersimpan diterapkan sedini mungkin supaya layar pertama yang
    // terlihat sudah memakai pilihan pengguna, bukan tema sistem.
    await muatTemaTersimpan(ref);

    if (!mounted) return;
    // Sudah punya PIN: layar kunci adalah tahap yang benar. Belum punya PIN dan
    // onboarding belum tuntas: pemasangan baru, langsung ke pembuatan PIN.
    // Onboarding yang sudah tuntas tanpa PIN (PIN dilewati) membuka aplikasi
    // langsung, karena tidak ada kunci yang perlu dibuka.
    setState(() {
      if (!pinAda && !_onboardingSelesai) {
        _tahap = _Tahap.buatPin;
      } else if (!pinAda) {
        _tahap = _Tahap.siap;
      } else {
        _tahap = _Tahap.terkunci;
      }
    });
  }

  void _setelahTerbuka() {
    // Kunci yang tertunda (timer) dibatalkan: aplikasi sudah terbuka, jadi
    // tidak boleh mengunci lagi hanya karena sisa waktu dari sesi sebelumnya.
    _timerKunci?.cancel();
    _keluarPada = null;
    // Izin sistem diminta sekali saja, setelah aplikasi benar-benar terbuka.
    setState(() => _tahap = _izinBelumDiminta ? _Tahap.izin : _Tahap.siap);
  }

  void _setelahPin() {
    _pinAda = true;
    // Izin sistem diminta sekali di awal, lalu langkah cadangan opsional.
    setState(() => _tahap = _Tahap.izin);
  }

  /// Dipanggil setelah izin diminta maupun saat langkah izin dilewati.
  ///
  /// Untuk pemasangan baru, tahap berikutnya adalah memulihkan data dari cloud.
  /// Untuk instalasi yang onboarding-nya sudah tuntas, langsung ke aplikasi.
  Future<void> _setelahIzin() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setIzinDiminta(true);
    if (!mounted) return;
    setState(() => _tahap = _onboardingSelesai ? _Tahap.siap : _Tahap.cadangan);
  }

  /// Dipanggil setelah pemulihan berhasil maupun saat langkah cadangan
  /// dilewati, jadi onboarding tidak pernah tertahan di sini.
  Future<void> _setelahCadangan() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setOnboardingSelesai(true);
    _onboardingSelesai = true;
    if (mounted) setState(() => _tahap = _Tahap.siap);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pembaruanKeamananProvider, (_, _) => _muatStatusPin());

    return switch (_tahap) {
      // Latar kosong sewarna tema: tidak ada yang bisa dikira halaman, dan
      // tidak ada kilatan layar kunci sebelum tujuan sebenarnya diketahui.
      _Tahap.memuat => const _TahapMemuat(),
      _Tahap.terkunci => LockPage(onTerbuka: _setelahTerbuka),
      _Tahap.buatPin => PinSetupPage(onSelesai: _setelahPin),
      _Tahap.izin => IzinPage(onSelesai: _setelahIzin),
      _Tahap.cadangan => TokenCadanganPage(onSelesai: _setelahCadangan),
      _Tahap.siap => const ShellUtama(),
    };
  }
}

/// Latar netral selama status PIN dan onboarding masih dibaca.
///
/// Sengaja tanpa spinner dan tanpa teks: pembacaan ini hanya butuh beberapa
/// milidetik, dan elemen yang berkedip lebih mengganggu daripada latar kosong.
class _TahapMemuat extends StatelessWidget {
  const _TahapMemuat();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: const SizedBox.expand(),
    );
  }
}
