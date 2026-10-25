import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

/// Layar kunci. Dirender pada frame pertama, tanpa splash.
///
/// Bila biometrik aktif, prompt langsung diminta setelah preferensi terbaca.
class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key, required this.onTerbuka});

  final VoidCallback onTerbuka;

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage> {
  static const int panjangPin = 6;

  String _pin = '';
  String? _galat;
  bool _sibuk = false;
  int _sisaDetik = 0;
  Timer? _timer;
  bool _biometrikDiminta = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _mulai());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _mulai() async {
    final sisa = await ref.read(pinHasherProvider).sisaTerkunci();
    if (sisa > Duration.zero) _mulaiHitung(sisa.inSeconds);
    await _cobaBiometrik();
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

  Future<void> _cobaBiometrik() async {
    if (_biometrikDiminta) return;
    _biometrikDiminta = true;

    final pengaturan = await ref.read(settingsRepositoryProvider.future);
    if (!await pengaturan.biometrikAktif()) return;

    final layanan = ref.read(biometricServiceProvider);
    if (!await layanan.tersedia()) return;

    final berhasil = await layanan.minta();
    if (berhasil && mounted) {
      await ref.read(pinHasherProvider).resetGagal();
      widget.onTerbuka();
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

    return Scaffold(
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
                TextButton.icon(
                  onPressed: _sibuk ? null : _cobaBiometrik,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Gunakan sidik jari'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
