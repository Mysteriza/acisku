import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/debug/log_debug.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

enum _Mode { memilih, verifikasiGanti, verifikasiMatikan, pinBaru, ulangi }

/// Pengelolaan PIN aplikasi: mengaktifkan, mengganti, atau mematikan.
///
/// Setiap perubahan wajib melewati verifikasi PIN yang sedang berlaku, walau
/// sesi ini sudah terbuka. Tanpa itu, siapa pun yang memegang perangkat yang
/// sedang tidak terkunci bisa mengganti atau mematikan kunci sesukanya.
class PinPage extends ConsumerStatefulWidget {
  const PinPage({super.key});

  @override
  ConsumerState<PinPage> createState() => _PinPageState();
}

class _PinPageState extends ConsumerState<PinPage> {
  static const int _panjang = 6;

  _Mode _mode = _Mode.memilih;
  bool _memuat = true;
  bool _adaPin = false;
  bool _sibuk = false;
  String _pin = '';
  String _pinBaru = '';
  String? _galat;
  int _sisaDetik = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _muat() async {
    final ada = await ref.read(pinHasherProvider).sudahDiatur();
    if (!mounted) return;
    setState(() {
      _adaPin = ada;
      _memuat = false;
    });
  }

  Future<void> _ketik(String digit) async {
    if (_sibuk || _sisaDetik > 0 || _pin.length >= _panjang) return;

    final baru = '$_pin$digit';
    setState(() {
      _pin = baru;
      _galat = null;
    });
    if (baru.length == _panjang) await _proses(baru);
  }

  void _hapus() {
    if (_sibuk || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _proses(String pin) async {
    switch (_mode) {
      case _Mode.verifikasiGanti:
        await _verifikasi(
          pin,
          lanjut: () async {
            setState(() {
              _mode = _Mode.pinBaru;
              _pin = '';
            });
          },
        );
      case _Mode.verifikasiMatikan:
        await _verifikasi(pin, lanjut: _mintaKonfirmasiMatikan);
      case _Mode.pinBaru:
        setState(() {
          _pinBaru = pin;
          _pin = '';
          _mode = _Mode.ulangi;
        });
      case _Mode.ulangi:
        if (pin != _pinBaru) {
          setState(() {
            _pin = '';
            _galat = 'PIN tidak sama. Ulangi PIN baru.';
          });
          return;
        }
        await _simpanPinBaru();
      case _Mode.memilih:
        return;
    }
  }

  Future<void> _verifikasi(
    String pin, {
    required Future<void> Function() lanjut,
  }) async {
    setState(() => _sibuk = true);
    // Lewat cobaPin, bukan verify: jeda percobaan disimpan di penyimpanan aman
    // dan harus berlaku lintas layar. Memanggil verify langsung membuat layar
    // ini bisa ditebak tanpa batas hanya dengan keluar-masuk halaman.
    final hasil = await ref.read(pinHasherProvider).cobaPin(pin);
    if (!mounted) return;

    if (hasil.cocok) {
      setState(() {
        _sibuk = false;
        _pin = '';
      });
      await lanjut();
      return;
    }

    final jeda = hasil.jeda.inSeconds;
    setState(() {
      _pin = '';
      _sibuk = false;
      _galat = jeda > 0
          ? 'Terlalu banyak percobaan. Tunggu $jeda detik.'
          : 'PIN salah. Coba lagi.';
    });
    if (jeda > 0) _mulaiHitung(jeda);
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

  Future<void> _simpanPinBaru() async {
    setState(() => _sibuk = true);

    final hasher = ref.read(pinHasherProvider);
    await hasher.setPin(_pinBaru);
    await hasher.resetGagal();
    LogDebug.instance.info(
      '[keamanan] PIN ${_adaPin ? 'diperbarui' : 'diaktifkan'}.',
    );
    ref.read(pembaruanKeamananProvider.notifier).state++;

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(_adaPin ? 'PIN diperbarui.' : 'PIN aktif kembali.'),
      ),
    );
  }

  Future<void> _mintaKonfirmasiMatikan() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Matikan PIN?'),
        content: const Text(
          'Mulai sekarang Acisku terbuka tanpa PIN, jadi siapa pun yang '
          'memegang perangkat ini bisa melihat catatan keuanganmu.\n\n'
          'Sidik jari ikut dimatikan. Catatan tetap terenkripsi dan bisa '
          'dinyalakan lagi kapan saja lewat halaman ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Matikan PIN'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _sibuk = true);
    await ref.read(pinHasherProvider).hapus();
    LogDebug.instance.info('[keamanan] PIN dimatikan.');
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBiometrikAktif(false);
    ref.read(pembaruanKeamananProvider.notifier).state++;

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('PIN dimatikan. Acisku terbuka tanpa kunci.'),
      ),
    );
  }

  void _mulaiUbah(_Mode mode) {
    setState(() {
      _mode = mode;
      _pin = '';
      _pinBaru = '';
      _galat = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('PIN aplikasi')),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Spacing.lg),
                  child: _mode == _Mode.memilih
                      ? _pilihan(tema)
                      : _masukan(tema),
                ),
              ),
            ),
    );
  }

  Widget _pilihan(ThemeData tema) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          _adaPin ? Icons.lock_outline : Icons.lock_open,
          size: 40,
          color: tema.colorScheme.primary,
        ),
        const SizedBox(height: Spacing.md),
        Text(
          _adaPin ? 'PIN aktif' : 'PIN tidak aktif',
          style: tema.textTheme.titleMedium,
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          _adaPin
              ? 'Acisku meminta PIN saat dibuka atau setelah ditinggalkan.'
              : 'Acisku terbuka tanpa kunci. Catatan tetap terenkripsi.',
          textAlign: TextAlign.center,
          style: tema.textTheme.bodySmall,
        ),
        const SizedBox(height: Spacing.xl),
        if (_adaPin) ...[
          FilledButton.tonal(
            onPressed: () => _mulaiUbah(_Mode.verifikasiGanti),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetSentuh),
            ),
            child: const Text('Ganti PIN'),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton(
            onPressed: () => _mulaiUbah(_Mode.verifikasiMatikan),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetSentuh),
              foregroundColor: tema.colorScheme.error,
            ),
            child: const Text('Matikan PIN'),
          ),
        ] else
          FilledButton(
            onPressed: () => _mulaiUbah(_Mode.pinBaru),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetSentuh),
            ),
            child: const Text('Aktifkan PIN'),
          ),
        const SizedBox(height: Spacing.lg),
        Text(
          'PIN disimpan sebagai hash Argon2id, bukan angka aslinya, dan tidak '
          'bisa dipulihkan bila lupa. Kalau itu terjadi, pasang ulang Acisku '
          'lalu pulihkan dari backup cloud.',
          textAlign: TextAlign.center,
          style: tema.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _masukan(ThemeData tema) {
    final judul = switch (_mode) {
      _Mode.verifikasiGanti ||
      _Mode.verifikasiMatikan => 'Masukkan PIN saat ini',
      _Mode.pinBaru => _adaPin ? 'PIN baru' : 'Buat PIN',
      _Mode.ulangi => 'Ulangi PIN baru',
      _Mode.memilih => '',
    };
    final keterangan = switch (_mode) {
      _Mode.verifikasiGanti => 'Untuk mengganti PIN yang sekarang dipakai.',
      _Mode.verifikasiMatikan =>
        'Untuk memastikan yang mematikan PIN memang '
            'pemilik perangkat ini.',
      _Mode.pinBaru => 'Enam angka. Hindari tanggal lahir atau angka berulang.',
      _Mode.ulangi =>
        'Ketik sekali lagi untuk memastikan tidak ada salah ketik.',
      _Mode.memilih => '',
    };

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(judul, style: tema.textTheme.headlineSmall),
        const SizedBox(height: Spacing.xs),
        Text(
          keterangan,
          textAlign: TextAlign.center,
          style: tema.textTheme.bodySmall,
        ),
        const SizedBox(height: Spacing.xl),
        PinPad(
          panjang: _panjang,
          terisi: _pin.length,
          galat: _galat,
          nonaktif: _sibuk || _sisaDetik > 0,
          onKetik: _ketik,
          onHapus: _hapus,
        ),
        const SizedBox(height: Spacing.lg),
        TextButton(
          onPressed: _sibuk ? null : () => _mulaiUbah(_Mode.memilih),
          child: const Text('Batal'),
        ),
      ],
    );
  }
}
