import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/google_auth_service.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/backup/pemicu_otomatis.dart';
import '../../../core/network/koneksi_service.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/lebar_konten.dart';
import '../../../core/widgets/takik_tombol.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/widget_bridge/home_widget_service.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../assistant/presentation/assistant_page.dart';
import '../../home/presentation/home_page.dart';
import '../../reports/presentation/reports_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../../transactions/presentation/add_transaction_page.dart';

/// Kerangka bawah: Beranda, Asisten, Tambah, Laporan, Pengaturan.
class ShellUtama extends ConsumerStatefulWidget {
  const ShellUtama({super.key});

  @override
  ConsumerState<ShellUtama> createState() => _ShellUtamaState();
}

class _ShellUtamaState extends ConsumerState<ShellUtama>
    with WidgetsBindingObserver {
  /// Diameter tombol tambah dan jarak turunnya dari tepi atas bilah. Angka ini
  /// juga dipakai takik navigasi, jadi lengkungan selalu pas.
  static const double _ukuranTombol = 68;
  static const double _turunTombol = 10;
  static const double _marginTakik = 8;

  int _indeks = 0;
  bool _formTerbuka = false;
  StreamSubscription<Uri?>? _ketukanWidget;
  Timer? _timerBackup;

  /// Dipakai juga di `dispose`, jadi disimpan sebagai field.
  late final KoneksiService _koneksi = ref.read(koneksiProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _koneksi.online.addListener(_saatKoneksiBerubah);
    _pasangKetukanWidget();
    unawaited(_segarkanWidget());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_backupOtomatis());
    });

    // Selama aplikasi terbuka, cadangan dicoba berkala. Aturan kapan boleh
    // mengunggah tetap dipegang `PemicuOtomatis` (jeda minimum + umur 24 jam),
    // jadi timer ini hanya pemicu, bukan penentu.
    _timerBackup = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(_backupOtomatis()),
    );
  }

  @override
  void dispose() {
    _koneksi.online.removeListener(_saatKoneksiBerubah);
    _timerBackup?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_ketukanWidget?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _koneksi.segarkan();
      unawaited(_segarkanWidget());
      unawaited(_backupOtomatis());
    }
  }

  /// Koneksi kembali: langsung coba cadangkan, tanpa menunggu timer lima menit.
  void _saatKoneksiBerubah() {
    if (!mounted || !_koneksi.online.value) return;
    unawaited(_backupOtomatis());
  }

  /// Angka pada widget layar utama bukan jalur kritis: kegagalan diperbarui
  /// cukup membuat widget menampilkan angka terakhir yang tersimpan.
  Future<void> _segarkanWidget() async {
    try {
      await sinkronkanWidget(ref);
    } on Object {
      return;
    }
  }

  /// Backup otomatis dijalankan sekali saat aplikasi dibuka, tanpa menahan
  /// frame pertama dan tanpa mengganggu pengguna bila gagal.
  ///
  /// Dilewati saat offline: mencoba mengunggah tanpa jaringan hanya tercatat
  /// sebagai kegagalan harian dan membuat cadangan tidak dicoba lagi hari itu.
  Future<void> _backupOtomatis() async {
    if (!_koneksi.online.value) return;
    if (!GoogleAuthService.instance.sudahMasuk) return;

    try {
      final repo = await ref.read(settingsRepositoryProvider.future);
      final db = await ref.read(appDatabaseProvider.future);
      final cipher = ref.read(backupCipherProvider);

      await PemicuOtomatis(
        layanan: BackupService(db, cipher),
        repo: repo,
        punyaPassphrase: cipher.punyaPassphrase,
        mintaToken: GoogleAuthService.instance.mintaTokenAkses,
      ).mungkinJalankan();
    } on Object {
      return;
    }
  }

  Future<void> _pasangKetukanWidget() async {
    _ketukanWidget = HomeWidgetService.ketukan.listen(_tanganiUri);
    final uri = await HomeWidgetService.peluncuranAwal();
    if (uri != null) _tanganiUri(uri);
  }

  /// Hanya `acisku://add` yang dikenali; URI lain cukup membuka aplikasi.
  void _tanganiUri(Uri? uri) {
    if (uri == null || uri.host != 'add' || !mounted) return;
    unawaited(_bukaTambah());
  }

  /// Tombol tengah langsung membuka form catat transaksi.
  ///
  /// Sebelumnya tombol ini hanya memunculkan lembar pilihan (manual/suara/
  /// transfer). Lembar itu menambah satu ketukan tanpa menambah kemampuan:
  /// input suara sudah ada di dalam form, dan transfer punya tombol sendiri di
  /// seksi dompet Beranda.
  Future<void> _bukaTambah() async {
    if (_formTerbuka || !mounted) return;

    _formTerbuka = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AddTransactionPage(),
        fullscreenDialog: true,
      ),
    );
    _formTerbuka = false;
    if (mounted) unawaited(_segarkanWidget());
  }

  /// Menangani tombol kembali Android.
  ///
  /// Aturannya: kembali ke Beranda dulu bila sedang di tab lain; di Beranda
  /// aplikasi hanya keluar setelah pengguna mengonfirmasi.
  Future<void> _tanganiKembali() async {
    if (_indeks != 0) {
      setState(() => _indeks = 0);
      return;
    }

    final keluar = await konfirmasiSederhana(
      context,
      judul: 'Keluar dari Acisku?',
      pesan: 'Aplikasi akan ditutup. Datamu tetap tersimpan.',
      labelYa: 'Keluar',
    );
    if (keluar) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return PopScope(
      // Rute ini tidak pernah ditutup sistem secara langsung; setiap tekanan
      // tombol kembali diarahkan lewat [_tanganiKembali].
      canPop: false,
      onPopInvokedWithResult: (sudahPop, _) {
        if (sudahPop) return;
        unawaited(_tanganiKembali());
      },
      child: Scaffold(
        body: LebarKonten(
          maks: 720,
          child: IndexedStack(
            index: _indeks,
            children: const [
              HomePage(),
              AssistantPage(),
              ReportsPage(),
              SettingsPage(),
            ],
          ),
        ),
        floatingActionButton: Transform.translate(
          // Tombol digeser turun tanpa mengubah titik doknya; takik navigasi
          // memakai angka yang sama supaya lekukannya ikut turun.
          offset: const Offset(0, _turunTombol),
          child: SizedBox(
            width: _ukuranTombol,
            height: _ukuranTombol,
            child: FloatingActionButton(
              onPressed: _bukaTambah,
              tooltip: 'Catat transaksi',
              backgroundColor: tema.colorScheme.primary,
              foregroundColor: tema.colorScheme.onPrimary,
              elevation: 3,
              shape: const CircleBorder(),
              child: const Icon(Icons.add, size: 32),
            ),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: BottomAppBar(
          // Takik dihitung dari ukuran dan posisi tombol di atas.
          shape: const TakikTombol(
            radius: _ukuranTombol / 2,
            turun: _turunTombol,
            margin: _marginTakik,
          ),
          elevation: 0,
          // Warna solid. Versi pil sebelumnya digantung di atas `extendBody`,
          // sehingga konten terlihat menembus bilah navigasi.
          color: tema.colorScheme.surfaceContainerHigh,
          padding: EdgeInsets.zero,
          height: 68,
          child: Row(
            children: [
              _ItemNav(
                ikon: Icons.home_outlined,
                ikonAktif: Icons.home,
                label: 'Beranda',
                aktif: _indeks == 0,
                onTap: () => setState(() => _indeks = 0),
              ),
              _ItemNav(
                ikon: Icons.auto_awesome_outlined,
                ikonAktif: Icons.auto_awesome,
                label: 'Asisten',
                aktif: _indeks == 1,
                onTap: () => setState(() => _indeks = 1),
              ),
              // Ruang tengah mengikuti lebar tombol plus takiknya.
              const SizedBox(width: _ukuranTombol + _marginTakik),
              _ItemNav(
                ikon: Icons.bar_chart_outlined,
                ikonAktif: Icons.bar_chart,
                label: 'Laporan',
                aktif: _indeks == 2,
                onTap: () => setState(() => _indeks = 2),
              ),
              _ItemNav(
                ikon: Icons.settings_outlined,
                ikonAktif: Icons.settings,
                label: 'Pengaturan',
                aktif: _indeks == 3,
                onTap: () => setState(() => _indeks = 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemNav extends StatelessWidget {
  const _ItemNav({
    required this.ikon,
    required this.ikonAktif,
    required this.label,
    required this.aktif,
    required this.onTap,
  });

  final IconData ikon;
  final IconData ikonAktif;
  final String label;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = aktif
        ? tema.colorScheme.primary
        : tema.colorScheme.onSurfaceVariant;

    // Skala teks dikunci: label navigasi hanya punya satu baris sempit, dan
    // pembesaran teks sistem membuat "Pengaturan" terpotong.
    return Expanded(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.0,
        child: InkResponse(
          onTap: onTap,
          radius: 32,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(aktif ? ikonAktif : ikon, size: 22, color: warna),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: warna,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
