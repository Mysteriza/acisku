import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/cadangan_kripto.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/security/kunci_cadangan.dart';
import '../../../core/settings/preferensi_runtime.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Pemulihan cadangan pada perangkat baru, sebelum PIN dibuat.
///
/// Satu PIN untuk satu hal: PIN yang diketik dipakai membuka amplop cadangan
/// **dan** langsung menjadi PIN aplikasi di perangkat ini. Tanpa ini pengguna
/// harus membuat PIN baru lalu dimintai PIN lama — dua input untuk satu hal
/// yang sama.
///
/// Setelah PIN diadopsi dengan salt dari amplop, hash PIN lokal identik dengan
/// hash di perangkat asal, jadi pencadangan dan pemulihan berikutnya di
/// perangkat ini berjalan tanpa PIN sama sekali.
class PulihkanAwalPage extends ConsumerStatefulWidget {
  const PulihkanAwalPage({
    super.key,
    required this.onSelesai,
    required this.onBatal,
  });

  /// Pemulihan berhasil dan PIN aplikasi sudah terpasang.
  final VoidCallback onSelesai;

  /// Pengguna memilih membuat PIN baru saja.
  final VoidCallback onBatal;

  @override
  ConsumerState<PulihkanAwalPage> createState() => _PulihkanAwalPageState();
}

class _PulihkanAwalPageState extends ConsumerState<PulihkanAwalPage> {
  /// Panjang PIN aplikasi. PIN cadangan yang panjangnya lain tetap bisa dipakai
  /// membuka amplop, tetapi tidak bisa dipakai membuka layar kunci.
  static const int panjangPin = 6;

  final _token = TextEditingController();
  final _pin = TextEditingController();

  bool _memuat = true;
  bool _sibuk = false;
  bool _tokenAda = false;
  bool _pakaiTokenLain = false;
  bool _lihatToken = false;
  bool _lihatPin = false;
  String? _galat;

  /// PIN yang diketik tidak cocok dengan amplop cadangan. Menampilkan jalan
  /// keluar "lupa PIN", karena mengulang PIN yang sama tidak akan berhasil.
  bool _pinSalah = false;

  @override
  void initState() {
    super.initState();
    _periksaToken();
  }

  @override
  void dispose() {
    _token.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _periksaToken() async {
    final remote = ref.read(backupRemoteProvider);
    await remote.siapkanToken();
    final ada = await remote.punyaToken();
    if (!mounted) return;
    setState(() {
      _tokenAda = ada;
      _memuat = false;
    });
  }

  void _pesanGalat(String teks) => setState(() => _galat = teks);

  /// Menjelaskan apa yang bisa dilakukan saat PIN lama tidak diingat.
  ///
  /// Tidak ada tombol "lupakan PIN": amplop cadangan hanya bisa dibuka dengan
  /// PIN yang dipakai saat mencadangkan, dan Acisku tidak menyimpan salinan PIN
  /// maupun kunci cadangan. Karena itu satu-satunya jalan keluar adalah mulai
  /// dari kosong — dan itu harus dikatakan apa adanya, bukan disembunyikan.
  Future<void> _lupaPin() async {
    final mulaiKosong = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('PIN lama tidak bisa dipulihkan'),
        content: const Text(
          'Cadangan dikunci oleh PIN yang dipakai saat mencadangkannya. Acisku '
          'tidak menyimpan salinan PIN atau kunci cadangan itu, jadi data di '
          'cloud tidak bisa dibuka tanpa PIN tersebut.\n\n'
          'Yang bisa dilakukan: coba PIN lain, atau mulai dari kosong dengan PIN '
          'baru. Cadangan lama tetap tersimpan di server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Coba lagi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Mulai dari kosong'),
          ),
        ],
      ),
    );

    if (mulaiKosong == true && mounted) widget.onBatal();
  }

  Future<void> _pulihkan() async {
    if (_sibuk) return;

    final perluToken = !_tokenAda || _pakaiTokenLain;
    final teksToken = _token.text.trim();
    final pin = _pin.text.trim();

    if (perluToken && teksToken.isEmpty) {
      _pesanGalat('Token belum diisi.');
      return;
    }
    if (pin.length < 4) {
      _pesanGalat('PIN minimal 4 angka.');
      return;
    }

    setState(() {
      _sibuk = true;
      _galat = null;
    });

    try {
      final layanan = await ref.read(backupServiceProvider.future);
      if (perluToken) {
        await layanan.simpanTokenTerverifikasi(teksToken);
      }

      final terbaru = await layanan.cadanganTerbaru();
      if (!mounted) return;
      if (terbaru == null) {
        setState(() {
          _tokenAda = true;
          _pakaiTokenLain = false;
          _galat =
              'Token benar, tetapi belum ada backup di server. Pilih "Buat '
              'PIN baru" untuk mulai mencatat dari kosong.';
        });
        return;
      }

      // PIN selalu tersedia di layar ini, jadi amplop bisa langsung dibuka
      // tanpa pemeriksaan terpisah — cadangan lama tanpa amplop juga tidak
      // memakai PIN ini untuk membuka apa pun, hanya sebagai PIN aplikasi.
      final hasil = await layanan.pulihkanCadangan(terbaru, pin: pin);
      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);

      if (pin.length != panjangPin) {
        // Data sudah pulih, tetapi PIN selain 6 angka tidak bisa dipakai di
        // layar kunci. Kembali ke pembuatan PIN; isi cadangan tetap ada.
        widget.onBatal();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Data dipulihkan. Buat PIN 6 angka untuk membuka Acisku.',
              ),
            ),
          );
        return;
      }

      await _pasangPin(pin, hasil.parameterPin);
      if (!mounted) return;

      // Tema dan pengingat dari cadangan langsung dipakai, jadi aplikasi tidak
      // perlu dibuka ulang agar setelannya sesuai.
      await terapkanPreferensiTersimpan(ref);
      unawaited(sinkronkanWidget(ref));
      widget.onSelesai();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Data dipulihkan · ${hasil.jumlahTransaksi} transaksi.',
            ),
          ),
        );
    } on PinCadanganSalahFailure catch (e) {
      if (mounted) {
        setState(() => _pinSalah = true);
        _pesanGalat(e.pesan);
      }
    } on AciskuFailure catch (e) {
      if (mounted) _pesanGalat(e.pesan);
    } on Object {
      if (mounted) {
        _pesanGalat('Pemulihan gagal. Data lokal tidak diubah.');
      }
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  /// Menjadikan [pin] sebagai PIN aplikasi, memakai salt dari amplop bila ada.
  Future<void> _pasangPin(String pin, ParameterPin? parameter) async {
    final hasher = ref.read(pinHasherProvider);
    if (parameter == null) {
      await hasher.setPin(pin);
    } else {
      await hasher.setPinDenganSalt(
        pin,
        salt: parameter.salt,
        memori: parameter.memori,
        iterasi: parameter.iterasi,
        paralel: parameter.paralel,
      );
    }
    await hasher.resetGagal();

    // Kunci cadangan sesi disiapkan dari hash yang baru, supaya backup pertama
    // setelah pemulihan tidak menanyakan PIN.
    final bahan = await hasher.bahanCadangan();
    if (bahan == null) return;
    ref
        .read(kunciCadanganProvider.notifier)
        .simpan(
          await KunciCadangan.dariHashPin(bahan.hash, pinSalt: bahan.salt),
        );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tulisToken = !_tokenAda || _pakaiTokenLain;

    // Tombol kembali mengembalikan ke pembuatan PIN, bukan menutup aplikasi:
    // tahap ini masih bagian dari onboarding.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_sibuk) widget.onBatal();
      },
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(Spacing.lg),
            children: [
              const SizedBox(height: Spacing.lg),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_download_outlined,
                    size: 28,
                    color: tema.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: Spacing.lg),
              Text(
                'Pulihkan dari cadangan',
                textAlign: TextAlign.center,
                style: tema.textTheme.headlineSmall,
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                'Masukkan token server dan PIN yang kamu pakai di HP lama. PIN '
                'itu juga jadi PIN Acisku di HP ini, jadi tidak perlu bikin PIN '
                'baru.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall,
              ),
              const SizedBox(height: Spacing.xl),
              if (_memuat)
                const Center(child: CircularProgressIndicator())
              else ...[
                if (!tulisToken) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: tema.colorScheme.primary,
                      ),
                      const SizedBox(width: Spacing.sm),
                      const Expanded(
                        child: Text('Token cadangan siap dipakai.'),
                      ),
                      TextButton(
                        onPressed: _sibuk
                            ? null
                            : () => setState(() {
                                _pakaiTokenLain = true;
                                _galat = null;
                              }),
                        child: const Text('Ganti'),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                ] else ...[
                  TextField(
                    controller: _token,
                    obscureText: !_lihatToken,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Token cadangan',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _lihatToken = !_lihatToken),
                        icon: Icon(
                          _lihatToken ? Icons.visibility_off : Icons.visibility,
                        ),
                        tooltip: _lihatToken ? 'Sembunyikan' : 'Tampilkan',
                      ),
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                ],
                TextField(
                  controller: _pin,
                  autofocus: tulisToken == false,
                  obscureText: !_lihatPin,
                  keyboardType: TextInputType.number,
                  maxLength: 12,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'PIN dari HP lama',
                    helperText: 'Enam angka.',
                    errorText: _galat,
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _lihatPin = !_lihatPin),
                      icon: Icon(
                        _lihatPin ? Icons.visibility_off : Icons.visibility,
                      ),
                      tooltip: _lihatPin ? 'Sembunyikan' : 'Tampilkan',
                    ),
                  ),
                  onChanged: (_) {
                    if (_galat != null) setState(() => _galat = null);
                  },
                  onSubmitted: (_) => unawaited(_pulihkan()),
                ),
                if (_pinSalah) ...[
                  const SizedBox(height: Spacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _sibuk ? null : _lupaPin,
                      child: const Text('Lupa PIN lama?'),
                    ),
                  ),
                ],
                const SizedBox(height: Spacing.lg),
                FilledButton(
                  onPressed: _sibuk ? null : _pulihkan,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                  ),
                  child: _sibuk
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Pulihkan sekarang'),
                ),
                const SizedBox(height: Spacing.sm),
                TextButton(
                  onPressed: _sibuk ? null : widget.onBatal,
                  child: const Text('Mulai dari kosong'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
