import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

/// Layar kunci. Dirender pada frame pertama, tanpa splash.
///
/// Sidik jari adalah cara utama: dialog diminta **sekali** secara otomatis,
/// setelah jeda singkat agar lembar "Signing you in" milik Google sempat
/// tertutup. Setelah itu dialog hanya muncul bila pengguna menekan tombolnya
/// sendiri — dengan begitu menutup dialog tidak pernah memicu dialog baru.
class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key, required this.onTerbuka});

  final VoidCallback onTerbuka;

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage>
    with WidgetsBindingObserver {
  static const int panjangPin = 6;

  /// Jeda singkat setelah aplikasi benar-benar di depan, memberi waktu lembar
  /// "Signing you in" milik Google menutup dirinya sendiri.
  static const Duration _jedaOtomatis = Duration(milliseconds: 700);

  String _pin = '';
  String? _galat;
  bool _sibuk = false;
  int _sisaDetik = 0;
  Timer? _timer;

  /// Sidik jari siap dipakai (diaktifkan di pengaturan + perangkat mendukung).
  bool _biometrikSiap = false;

  /// Sedang menampilkan dialog. Mencegah dua permintaan sekaligus, dan selalu
  /// dikembalikan ke `false` agar tombol tidak pernah "mati" permanen.
  bool _meminta = false;

  /// Percobaan otomatis hanya sekali per sesi kunci.
  bool _otomatisDipakai = false;

  bool _terbuka = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _mulai());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Percobaan otomatis menunggu aplikasi benar-benar di depan.
  ///
  /// Saat aplikasi dibuka, lembar "Signing you in" milik Google bisa masih
  /// menutupi layar; meminta sidik jari saat itu akan gagal atau tertutup.
  /// Karena `_otomatisDipakai` hanya sekali per sesi kunci, menunggu di sini
  /// tidak bisa memicu dialog berulang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_terbuka) {
      unawaited(_cobaBiometrik(otomatis: true));
    }
  }

  Future<void> _mulai() async {
    final sisa = await ref.read(pinHasherProvider).sisaTerkunci();
    if (sisa > Duration.zero) _mulaiHitung(sisa.inSeconds);

    if (!await _siapkanBiometrik()) return;

    // Bila sudah di depan sekarang, tunggu sebentar lalu minta sekali. Bila
    // belum (lembar Google masih tampil), `didChangeAppLifecycleState` yang
    // akan memicunya setelah lembar itu tertutup.
    await Future<void>.delayed(_jedaOtomatis);
    if (!mounted || _terbuka) return;
    await _cobaBiometrik(otomatis: true);
  }

  void _mulaiHitung(int detik) {
    _timer?.cancel();
    setState(() => _sisaDetik = detik);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_sisaDetik <= 1) {
        t.cancel();
        setState(() {
          _sisaDetik = 0;
          _galat = null;
        });
      } else {
        setState(() => _sisaDetik--);
      }
    });
  }

  Future<bool> _siapkanBiometrik() async {
    final pengaturan = await ref.read(settingsRepositoryProvider.future);
    if (!await pengaturan.biometrikAktif()) return false;
    if (!await ref.read(biometricServiceProvider).tersedia()) return false;
    if (mounted && !_biometrikSiap) setState(() => _biometrikSiap = true);
    return true;
  }

  Future<void> _cobaBiometrik({bool otomatis = false}) async {
    if (_meminta || _terbuka) return;
    if (_sibuk || _sisaDetik > 0) return;

    if (otomatis) {
      if (_otomatisDipakai) return;
      _otomatisDipakai = true;
    }

    if (!_biometrikSiap && !await _siapkanBiometrik()) return;

    _meminta = true;
    final layanan = ref.read(biometricServiceProvider);
    var berhasil = false;
    try {
      berhasil = await layanan.minta();
    } finally {
      _meminta = false;
    }

    if (!mounted) return;
    if (berhasil) {
      _terbuka = true;
      await ref.read(pinHasherProvider).resetGagal();
      widget.onTerbuka();
      return;
    }

    // Hanya kegagalan teknis yang diberitahukan; pengguna yang menutup dialog
    // sendiri cukup melanjutkan dengan PIN tanpa pesan.
    final pesan = layanan.pesanGalat;
    if (pesan != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$pesan Pakai PIN di bawah.')));
    }
  }

  Future<void> _ketik(String digit) async {
    if (_sibuk || _sisaDetik > 0) return;
    if (_pin.length >= panjangPin) return;

    final baru = '$_pin$digit';
    setState(() {
      _pin = baru;
      _galat = null;
    });

    if (baru.length == panjangPin) await _periksa(baru);
  }

  void _hapus() {
    if (_sibuk || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _periksa(String pin) async {
    setState(() => _sibuk = true);
    final hasher = ref.read(pinHasherProvider);
    final cocok = await hasher.verify(pin);

    if (!mounted) return;

    if (cocok) {
      _terbuka = true;
      await hasher.resetGagal();
      widget.onTerbuka();
      return;
    }

    final jeda = await hasher.catatGagal();
    if (!mounted) return;
    setState(() {
      _pin = '';
      _sibuk = false;
      _galat = jeda > 0
          ? 'Terlalu banyak percobaan. Tunggu $jeda detik.'
          : 'PIN salah. Coba lagi.';
    });
    if (jeda > 0) _mulaiHitung(jeda);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Keluar dari aplikasi hanya diizinkan dari Beranda (dengan konfirmasi),
    // jadi tombol kembali di layar kunci tidak menutup aplikasi.
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/branding/logo.png',
                    width: 64,
                    height: 64,
                  ),
                  const SizedBox(height: Spacing.lg),
                  Text('Masukkan PIN', style: tema.textTheme.headlineSmall),
                  const SizedBox(height: Spacing.xs),
                  Text(
                    _sisaDetik > 0
                        ? 'Coba lagi dalam $_sisaDetik detik'
                        : 'Acisku terkunci',
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: Spacing.xl),
                  PinPad(
                    panjang: panjangPin,
                    terisi: _pin.length,
                    galat: _galat,
                    nonaktif: _sibuk || _sisaDetik > 0,
                    onKetik: _ketik,
                    onHapus: _hapus,
                  ),
                  const SizedBox(height: Spacing.lg),
                  if (_biometrikSiap)
                    TextButton.icon(
                      onPressed: _sibuk ? null : () => _cobaBiometrik(),
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Gunakan sidik jari'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
