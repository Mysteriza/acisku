import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/cadangan_kripto.dart';
import '../../../core/providers.dart';
import '../../../core/security/kunci_cadangan.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

/// Pembuatan PIN 6 digit. Boleh dilewati, dengan peringatan eksplisit.
class PinSetupPage extends ConsumerStatefulWidget {
  const PinSetupPage({
    super.key,
    required this.onSelesai,
    required this.onPulihkan,
  });

  final VoidCallback onSelesai;

  /// Membuka pemulihan cadangan: pengguna yang memasang ulang aplikasi tidak
  /// perlu membuat PIN baru dulu, karena PIN lamanya sekaligus jadi PIN baru.
  final VoidCallback onPulihkan;

  @override
  ConsumerState<PinSetupPage> createState() => _PinSetupPageState();
}

class _PinSetupPageState extends ConsumerState<PinSetupPage> {
  static const int panjangPin = 6;

  String _pertama = '';
  String _kedua = '';
  bool _tahapKonfirmasi = false;
  bool _sibuk = false;

  /// Sidik jari dinyalakan sekali saat PIN dibuat; satu-satunya kendali di
  /// layar kunci adalah ikon di slot kiri angka 0. Pengguna yang tidak mau
  /// memakainya bisa mematikan lewat Pengaturan.
  static const bool _biometrik = true;
  String? _galat;

  String get _aktif => _tahapKonfirmasi ? _kedua : _pertama;

  void _setAktif(String nilai) {
    if (_tahapKonfirmasi) {
      _kedua = nilai;
    } else {
      _pertama = nilai;
    }
  }

  Future<void> _ketik(String digit) async {
    if (_sibuk || _aktif.length >= panjangPin) return;

    setState(() {
      _setAktif('$_aktif$digit');
      _galat = null;
    });

    if (_aktif.length < panjangPin) return;

    if (!_tahapKonfirmasi) {
      setState(() => _tahapKonfirmasi = true);
      return;
    }

    if (_pertama != _kedua) {
      setState(() {
        _kedua = '';
        _galat = 'PIN tidak sama. Ulangi konfirmasi.';
      });
      return;
    }

    setState(() => _sibuk = true);
    await ref.read(pinHasherProvider).setPin(_pertama);
    await ref.read(pinHasherProvider).resetGagal();
    await ref
        .read(settingsRepositoryProvider.future)
        .then((repo) => repo.setBiometrikAktif(_biometrik));
    // Kunci cadangan disiapkan sekarang dari hash PIN yang baru dibuat, supaya
    // pencadangan pertama tidak meminta PIN lagi.
    final bahan = await ref.read(pinHasherProvider).bahanCadangan();
    if (!mounted) return;
    if (bahan != null) {
      final kunci = await KunciCadangan.dariHashPin(
        bahan.hash,
        pinSalt: bahan.salt,
      );
      if (!mounted) return;
      ref.read(kunciCadanganProvider.notifier).simpan(kunci);
    }
    widget.onSelesai();
  }

  void _hapus() {
    if (_sibuk || _aktif.isEmpty) return;
    setState(() => _setAktif(_aktif.substring(0, _aktif.length - 1)));
  }

  Future<void> _lewati() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Lewati PIN?'),
        content: const Text(
          'Tanpa PIN, siapa pun yang memegang perangkat ini bisa membuka '
          'Acisku dan melihat seluruh catatan keuangan Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Tetap lewati'),
          ),
        ],
      ),
    );
    if (yakin == true) widget.onSelesai();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Tangkapan layar dan rekaman layar sengaja dibiarkan aktif di seluruh
    // aplikasi, termasuk halaman PIN ini.
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _tahapKonfirmasi ? 'Ulangi PIN' : 'Buat PIN',
                  style: tema.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  'Enam angka. Dipakai membuka Acisku dan melindungi catatan '
                  'Anda bila perangkat dipinjam orang lain.',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                PinPad(
                  panjang: panjangPin,
                  terisi: _aktif.length,
                  galat: _galat,
                  nonaktif: _sibuk,
                  onKetik: _ketik,
                  onHapus: _hapus,
                ),
                const SizedBox(height: Spacing.lg),
                OutlinedButton.icon(
                  onPressed: _sibuk ? null : widget.onPulihkan,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                  ),
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  label: const Text('Sudah punya cadangan? Pulihkan'),
                ),
                const SizedBox(height: Spacing.sm),
                TextButton(
                  onPressed: _sibuk ? null : _lewati,
                  child: const Text('Lewati untuk sekarang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
