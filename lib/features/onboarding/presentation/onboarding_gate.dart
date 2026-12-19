import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/security/kunci_cadangan.dart';
import '../../../core/settings/preferensi_runtime.dart';
import '../../../core/theme/metrics.dart';
import '../../shell/presentation/shell_utama.dart';
import 'izin_page.dart';
import 'lock_page.dart';
import 'pin_setup_page.dart';
import 'pulihkan_awal_page.dart';
import 'token_page.dart';

enum _Tahap {
  memuat,
  galat,
  rusak,
  terkunci,
  buatPin,
  pulihkan,
  izin,
  cadangan,
  siap,
}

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
    // Dicatat sebelum gerbang: aktivitas latar belakang tetap perlu terlihat
    // walau aplikasi sedang terkunci atau PIN belum aktif.
    LogDebug.instance.info('[siklus] ${_namaStatus(state)}');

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

  static String _namaStatus(AppLifecycleState state) => switch (state) {
    AppLifecycleState.resumed => 'aplikasi ke depan',
    AppLifecycleState.inactive => 'aplikasi tidak aktif',
    AppLifecycleState.paused => 'aplikasi ke latar',
    AppLifecycleState.hidden => 'aplikasi tersembunyi',
    AppLifecycleState.detached => 'aplikasi dilepas',
  };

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
      LogDebug.instance.info('[kunci] jeda nol, terkunci saat ditinggalkan.');
      _kunciSekarang();
      return;
    }
    LogDebug.instance.info(
      '[kunci] dijadwalkan dalam ${jeda.inSeconds} detik.',
    );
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

    final kunciUlang = perluKunciUlang(
      jeda: jeda,
      keluarPada: keluar,
      kembaliPada: DateTime.now(),
    );
    LogDebug.instance.info(
      '[kunci] kembali setelah ${DateTime.now().difference(keluar).inSeconds} '
      'detik, ${kunciUlang ? 'terkunci' : 'tetap terbuka'}.',
    );
    if (kunciUlang) _kunciSekarang();
  }

  void _kunciSekarang() {
    if (!mounted || _tahap != _Tahap.siap) return;
    LogDebug.instance.info(
      '[kunci] terkunci, halaman di atas Beranda ditutup.',
    );
    // Kunci cadangan hanya hidup selama sesi terbuka; begitu aplikasi terkunci,
    // kuncinya dibuang dan PIN akan diminta lagi saat mencadangkan.
    ref.read(kunciCadanganProvider.notifier).lupakan();
    // Tutup setiap halaman yang menumpuk di atas Beranda. Layar kunci
    // menggantikan isi Beranda saja, sedangkan formulir dan halaman lain
    // berada di atasnya pada navigator akar — tanpa ini layar kunci bisa
    // tertutup halaman yang masih terbuka.
    ref.read(navigatorKeyProvider).currentState?.popUntil((r) => r.isFirst);
    setState(() => _tahap = _Tahap.terkunci);
  }

  Future<void> _periksa() async {
    final pinAda = await ref.read(pinHasherProvider).sudahDiatur();
    _pinAda = pinAda;

    try {
      final repo = await ref.read(settingsRepositoryProvider.future);
      _onboardingSelesai = await repo.onboardingSelesai();
      _izinBelumDiminta = !await repo.izinDiminta();
    } on DatabaseException {
      // Berkas database ada tetapi tidak bisa dibuka — kunci di Keystore hilang
      // (mis. data aplikasi dipulihkan dari perangkat lain, atau kunci dihapus
      // tanpa berkasnya). Tanpa layar ini aplikasi hanya menampilkan halaman
      // kosong tanpa jalan keluar.
      if (!mounted) return;
      setState(() => _tahap = _Tahap.galat);
      return;
    } on DatabaseRusakFailure {
      // Kunci cocok, tetapi isi berkasnya tidak konsisten. Sebabnya berbeda dari
      // kasus di atas, jadi pesannya juga berbeda: datanya masih ada di cloud
      // dan bisa dipulihkan, bukan hilang bersama kuncinya.
      if (!mounted) return;
      setState(() => _tahap = _Tahap.rusak);
      return;
    }

    // Preferensi tersimpan diterapkan sedini mungkin supaya layar pertama
    // sudah memakai pilihan pengguna, termasuk perhitungan Total Saldo.
    await muatPreferensiTersimpan(ref);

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

  /// Memeriksa ulang seluruh keadaan setelah data atau PIN berubah dari
  /// Pengaturan (reset catatan, hapus seluruh data, ganti/matikan PIN).
  Future<void> _periksaUlang() async {
    if (!mounted) return;
    _timerKunci?.cancel();
    _keluarPada = null;
    setState(() => _tahap = _Tahap.memuat);
    await _periksa();
  }

  /// Membuang database yang tidak terbaca, lalu membangun ulang dari kosong.
  ///
  /// Data lokal memang tidak bisa diselamatkan lagi (kuncinya hilang), tetapi
  /// cadangan di cloud tetap bisa dipulihkan pada langkah onboarding berikutnya.
  Future<void> _mulaiDariKosong() async {
    setState(() => _tahap = _Tahap.memuat);
    await ref.read(keyManagerProvider).hapusKunciDatabase();
    await _tutupDanHapusBerkas();
    await _periksa();
  }

  /// Membuang berkas yang rusak tanpa menyentuh kunci di Keystore.
  ///
  /// Kunci masih cocok dengan berkas **baru**, jadi tidak perlu dibuat ulang.
  /// Data lama tetap tidak terselamatkan, dan pemulihan dari cadangan berjalan
  /// seperti biasa sesudah pengguna membuka aplikasi dengan PIN-nya.
  Future<void> _hapusDataRusak() async {
    setState(() => _tahap = _Tahap.memuat);
    await _tutupDanHapusBerkas();
    await _periksa();
  }

  /// Menutup koneksi lebih dulu, baru menghapus berkasnya.
  ///
  /// Urutannya penting: menghapus berkas yang masih dipakai koneksi hidup
  /// hanya melepas namanya, sementara koneksi itu tetap bisa membuat ulang
  /// `-wal`/`-shm` di jalur yang kini milik database baru. Menutup lebih dulu
  /// memastikan tidak ada penulis tersisa saat berkasnya dibuang.
  Future<void> _tutupDanHapusBerkas() async {
    try {
      final db = await ref.read(appDatabaseProvider.future);
      await db.close();
    } on Object {
      // Database memang tidak bisa dibuka (itu alasan layar ini tampil), jadi
      // tidak ada koneksi yang perlu ditutup.
    }
    await hapusBerkasDatabase();
    ref.invalidate(appDatabaseProvider);
  }

  void _setelahTerbuka() {
    LogDebug.instance.info('[kunci] terbuka.');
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

  /// Setelah cadangan dipulihkan dari layar pembuatan PIN.
  ///
  /// Pemulihan sudah membawa seluruh data dan PIN aplikasi sudah terpasang,
  /// jadi langkah "pulihkan" di akhir onboarding tidak ditawarkan lagi. Status
  /// izin dibaca ulang dari database hasil pemulihan: kalau perangkat asal
  /// sudah pernah meminta izin, langkah itu dilewati juga.
  Future<void> _setelahPulihAwal() async {
    _pinAda = true;
    _onboardingSelesai = true;

    final repo = await ref.read(settingsRepositoryProvider.future);
    // Isi cadangan tidak memuat pembukuan perangkat, jadi penanda onboarding
    // harus ditulis sendiri di sini. Tanpa ini, mematikan PIN nanti akan
    // melempar pengguna kembali ke layar pembuatan PIN.
    await repo.setOnboardingSelesai(true);
    _izinBelumDiminta = !await repo.izinDiminta();
    if (!mounted) return;
    setState(() => _tahap = _izinBelumDiminta ? _Tahap.izin : _Tahap.siap);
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
    // Perubahan PIN atau penghapusan data dari Pengaturan mengubah tahap yang
    // benar, jadi seluruh pemeriksaan diulang — bukan hanya status PIN.
    ref.listen(pembaruanKeamananProvider, (_, _) => _periksaUlang());

    return switch (_tahap) {
      // Latar kosong sewarna tema: tidak ada yang bisa dikira halaman, dan
      // tidak ada kilatan layar kunci sebelum tujuan sebenarnya diketahui.
      _Tahap.memuat => const _TahapMemuat(),
      _Tahap.galat => _LayarGalatDatabase(onMulaiUlang: _mulaiDariKosong),
      _Tahap.rusak => _LayarDataRusak(onMulaiUlang: _hapusDataRusak),
      _Tahap.terkunci => LockPage(onTerbuka: _setelahTerbuka),
      _Tahap.buatPin => PinSetupPage(
        onSelesai: _setelahPin,
        onPulihkan: () => setState(() => _tahap = _Tahap.pulihkan),
      ),
      _Tahap.pulihkan => PulihkanAwalPage(
        onSelesai: _setelahPulihAwal,
        onBatal: () => setState(() => _tahap = _Tahap.buatPin),
      ),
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

/// Layar pemulihan saat database lokal tidak bisa dibuka.
///
/// Penyebabnya selalu sama: berkas database ada, tetapi kunci di Android
/// Keystore tidak lagi cocok (data aplikasi dipulihkan dari perangkat lain,
/// Keystore di-reset, atau kunci terhapus tanpa berkasnya). Data lokal tidak
/// bisa diselamatkan, tetapi pengguna harus tetap punya jalan keluar — tanpa
/// layar ini aplikasi hanya menampilkan halaman kosong.
class _LayarGalatDatabase extends StatelessWidget {
  const _LayarGalatDatabase({required this.onMulaiUlang});

  final VoidCallback onMulaiUlang;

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
                Icon(Icons.lock_reset, size: 48, color: tema.colorScheme.error),
                const SizedBox(height: Spacing.lg),
                Text(
                  'Data lokal tidak bisa dibuka',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'Kunci database di perangkat ini sudah tidak cocok dengan '
                  'berkasnya, jadi catatan di perangkat tidak bisa dibaca lagi. '
                  'Mulai dari kosong akan menghapus berkas itu; cadangan di '
                  'cloud tetap bisa dipulihkan pada langkah berikutnya.',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.xl),
                FilledButton(
                  onPressed: onMulaiUlang,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                  ),
                  child: const Text('Mulai dari kosong'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Layar saat kunci cocok tetapi isi berkasnya rusak.
///
/// Berkas rusak tidak bisa diperbaiki dari dalam aplikasi, dan menyimpannya
/// hanya membuat aplikasi gagal dibuka setiap kali dijalankan. Karena itu satu-
/// satunya jalan adalah memulai dari kosong, lalu memulihkan dari cadangan.
/// Yang penting: pengguna diberi tahu bahwa datanya **tidak hilang** selama
/// cadangan ada, dan PIN-nya tetap berlaku karena kunci Keystore tidak dihapus.
class _LayarDataRusak extends StatelessWidget {
  const _LayarDataRusak({required this.onMulaiUlang});

  final VoidCallback onMulaiUlang;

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
                Icon(
                  Icons.healing_outlined,
                  size: 48,
                  color: tema.colorScheme.error,
                ),
                const SizedBox(height: Spacing.lg),
                Text(
                  'Berkas data rusak',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'Catatan di perangkat ini tidak bisa dibaca lagi, biasanya '
                  'karena perangkat mati saat aplikasi sedang menyimpan. '
                  'PIN Anda tetap berlaku.',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'Setelah dimulai dari kosong, buka Pengaturan → Cadangan dan '
                  'pulihkan dari backup terakhir.',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.xl),
                FilledButton(
                  onPressed: onMulaiUlang,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetSentuh),
                  ),
                  child: const Text('Mulai dari kosong'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
