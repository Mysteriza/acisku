import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/cadangan_kripto.dart';
import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/security/kunci_cadangan.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

/// Layar kunci. Dirender pada frame pertama, tanpa splash.
///
/// Sidik jari adalah cara utama: dialog diminta **sekali** secara otomatis,
/// setelah jeda singkat agar transisi ke layar kunci selesai dulu. Setelah itu
/// dialog hanya muncul bila pengguna menekan tombolnya sendiri — dengan begitu
/// menutup dialog tidak pernah memicu dialog baru.
class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key, required this.onTerbuka});

  final VoidCallback onTerbuka;

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage>
    with WidgetsBindingObserver {
  static const int panjangPin = 6;

  /// Jeda singkat setelah aplikasi benar-benar di depan, supaya dialog
  /// biometrik tidak diminta saat transisi layar masih berjalan.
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
  /// Saat aplikasi dibuka, animasi sistem bisa masih berjalan; meminta sidik
  /// jari saat itu membuat dialognya langsung ditutup OS. Pemintaannya ditunda
  /// sebentar dan tetap dijaga `_otomatisDipakai`, jadi tidak bisa berulang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_terbuka) {
      unawaited(_cobaBiometrikTertunda());
    }
  }

  /// Minta sidik jari sekali setelah aplikasi stabil di depan.
  Future<void> _cobaBiometrikTertunda() async {
    await Future<void>.delayed(_jedaOtomatis);
    if (!mounted || _terbuka) return;
    await _cobaBiometrik(otomatis: true);
  }

  /// `true` bila aplikasi sedang di depan dan benar-benar terlihat.
  bool get _diDepan {
    final status = WidgetsBinding.instance.lifecycleState;
    return status == null || status == AppLifecycleState.resumed;
  }

  Future<void> _mulai() async {
    final sisa = await ref.read(pinHasherProvider).sisaTerkunci();
    if (sisa > Duration.zero) _mulaiHitung(sisa.inSeconds);

    if (!await _siapkanBiometrik()) return;

    // Bila sudah di depan sekarang, tunggu sebentar lalu minta sekali. Bila
    // belum, `didChangeAppLifecycleState` yang akan memicunya setelah layar
    // benar-benar aktif.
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
      // Dialog sidik jari yang diminta saat aplikasi belum di depan akan
      // langsung ditutup sistem, lalu pengguna harus memindai dua kali.
      // Percobaan otomatis menunggu sampai benar-benar terlihat.
      if (!_diDepan) return;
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

  /// Menyiapkan kunci cadangan dari hash PIN yang tersimpan.
  ///
  /// Hash-nya sudah ada di Keystore, jadi turunannya lewat HKDF saja — tidak
  /// ada Argon2id yang harus dijalankan ulang dan PIN tidak perlu diingat lagi
  /// saat mencadangkan.
  Future<void> _simpanKunciCadangan() async {
    final bahan = await ref.read(pinHasherProvider).bahanCadangan();
    if (bahan == null) return;
    final kunci = await KunciCadangan.dariHashPin(
      bahan.hash,
      pinSalt: bahan.salt,
    );
    if (!mounted) return;
    ref.read(kunciCadanganProvider.notifier).simpan(kunci);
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
      // Kunci cadangan disiapkan dari hash PIN yang tersimpan, supaya
      // mencadangkan tidak perlu meminta PIN lagi selama sesi ini. Disiapkan
      // SEBELUM halaman ini ditutup: setelah `onTerbuka` layar kunci dibuang,
      // jadi `ref` sudah tidak sah lagi.
      await _simpanKunciCadangan();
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
          child: LayoutBuilder(
            builder: (context, batas) {
              // Saat HP diputar mendatar, tinggi layar hanya ~390 dp. Logo dan
              // jarak besar membuat baris angka terbawah keluar layar, jadi
              // dalam mode ini tampilan dipadatkan.
              final pendek = batas.maxHeight < 560;

              return Center(
                child: SingleChildScrollView(
                  // Ruang bawah ekstra di mode mendatar: baris angka terakhir
                  // kalau tidak diberi jarak akan tertutup bilah navigasi
                  // gestur yang mengambang di tepi bawah layar.
                  padding: EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.lg,
                    pendek ? Spacing.xxl : Spacing.lg,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!pendek) ...[
                        Image.asset(
                          'assets/branding/logo.png',
                          width: 64,
                          height: 64,
                        ),
                        const SizedBox(height: Spacing.lg),
                      ],
                      Text('Masukkan PIN', style: tema.textTheme.headlineSmall),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        _sisaDetik > 0
                            ? 'Coba lagi dalam $_sisaDetik detik'
                            : 'Acisku terkunci',
                        style: tema.textTheme.bodySmall,
                      ),
                      SizedBox(height: pendek ? Spacing.sm : Spacing.xl),
                      PinPad(
                        panjang: panjangPin,
                        terisi: _pin.length,
                        galat: _galat,
                        nonaktif: _sibuk || _sisaDetik > 0,
                        ukuranTombol: pendek ? 48 : 72,
                        padat: pendek,
                        onKetik: _ketik,
                        onHapus: _hapus,
                        // Tombol sidik jari menempati slot kosong di kiri angka
                        // 0, jadi tidak ada ruang terbuang di papan angka.
                        onBiometrik: _biometrikSiap && !_sibuk
                            ? () => _cobaBiometrik()
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
