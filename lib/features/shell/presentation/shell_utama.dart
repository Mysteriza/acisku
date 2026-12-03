import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/backup_otomatis.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/network/koneksi_service.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../core/widgets/lebar_konten.dart';
import '../../../core/widgets/takik_tombol.dart';
import '../../../services/notifications/notification_service.dart';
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
  static const double _ukuranTombol = TombolTambah.diameter;
  static const double _turunTombol = TombolTambah.turun;
  static const double _marginTakik = TombolTambah.marginTakik;

  int _indeks = 0;
  bool _formTerbuka = false;
  StreamSubscription<Uri?>? _ketukanWidget;
  StreamSubscription<String>? _ketukanNotifikasi;

  /// Dipakai juga di `dispose`, jadi disimpan sebagai field.
  late final KoneksiService _koneksi = ref.read(koneksiProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pasangKetukanWidget();
    _ketukanNotifikasi = NotificationService.ketukan.listen((aksi) {
      if (aksi == NotificationService.aksiTambah) unawaited(_bukaTambah());
    });
    unawaited(_segarkanWidget());
    // Cadangan otomatis sekali per pembukaan aplikasi: kerangka ini baru hidup
    // setelah layar kunci dilewati, jadi pencadangan tidak pernah berjalan di
    // belakang kunci.
    unawaited(ref.read(backupOtomatisProvider).jalankanSekali());
    // Aplikasi yang baru dibuka dari widget atau dari pengingat harus langsung
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_periksaAksiWidget());
        _periksaAksiNotifikasi();
        unawaited(_catatLogBank());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_ketukanWidget?.cancel());
    unawaited(_ketukanNotifikasi?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _koneksi.segarkan();
      unawaited(_segarkanWidget());
      // Ketukan widget saat aplikasi sudah berjalan hanya sampai ke sini lewat
      // penanda aksi: aktivitas menerima intent baru, bukan alur Dart.
      unawaited(_periksaAksiWidget());
      _periksaAksiNotifikasi();
      unawaited(_catatLogBank());
      return;
    }

    // Aplikasi ditinggalkan: cara terakhir menyelamatkan data sebelum proses
    // dimatikan pengguna. Android tidak menjamin kode sempat berjalan pada
    // tutup paksa, jadi ini kesempatan tambahan, bukan jaminan.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(ref.read(backupOtomatisProvider).jalankan());
    }
  }

  /// Menyalin catatan aktivitas yang dibuat sisi Android saat aplikasi tidak
  /// berjalan (pembaca notifikasi bank) ke `debug.log`.
  Future<void> _catatLogBank() async {
    final baris = await HomeWidgetService.ambilLogBank();
    for (final isi in baris) {
      LogDebug.instance.info('[bank] $isi');
    }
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

  Future<void> _pasangKetukanWidget() async {
    _ketukanWidget = HomeWidgetService.ketukan.listen(_tanganiUri);
    final uri = await HomeWidgetService.peluncuranAwal();
    if (uri != null) _tanganiUri(uri);
  }

  /// Menjalankan aksi yang dititipkan widget atau notifikasi bank.
  ///
  /// Tombol "Catat Transaksi" di widget harus langsung membuka formulir, bukan
  /// Beranda. Penanda aksi dipakai karena intent yang meluncurkan aktivitas
  /// tidak bisa dibaca Dart saat aplikasi masih terkunci.
  Future<void> _periksaAksiWidget() async {
    final aksi = await HomeWidgetService.aksiMenunggu();
    if (!mounted) return;

    if (aksi == HomeWidgetService.aksiTambah) {
      HomeWidgetService.selesaikanAksi();
      unawaited(_bukaTambah());
      return;
    }

    if (aksi == HomeWidgetService.aksiCatatBank) {
      HomeWidgetService.selesaikanAksi();
      final id = await HomeWidgetService.kandidatMenungguId();
      if (!mounted) return;
      unawaited(_bukaCatatBank(id));
    }
  }

  /// Pengingat yang diketuk langsung membuka formulir catat, bukan Beranda.
  ///
  /// Kerangka ini hanya hidup setelah aplikasi terbuka, jadi ketukan yang
  /// datang saat terkunci tetap menunggu sampai PIN benar — bukan membuka
  /// formulir di belakang layar kunci.
  void _periksaAksiNotifikasi() {
    final aksi = NotificationService.aksiMenunggu();
    if (!mounted || aksi == null) return;
    NotificationService.selesaikanAksi();
    if (aksi == NotificationService.aksiTambah) unawaited(_bukaTambah());
  }

  /// Hanya URI yang dikenal **dan** membawa nonce instalasi yang dilayani.
  ///
  /// `MainActivity` diekspor, jadi URI bisa datang dari aplikasi lain lewat
  /// action yang dibaca plugin `home_widget`. Tanpa pemeriksaan nonce, jalur
  /// ini menjadi pintu kedua yang tidak dijaga `AksiWidget`.
  Future<void> _tanganiUri(Uri? uri) async {
    if (uri == null || !mounted) return;
    final nonce = await HomeWidgetService.nonceAksi();
    if (!mounted || !aksiWidgetSah(uri, nonce)) return;
    if (uri.host == 'add') {
      unawaited(_bukaTambah());
    } else if (uri.host == 'catat-bank') {
      unawaited(_bukaCatatBank());
    }
  }

  /// Membuka formulir yang sudah terisi dari notifikasi bank.
  ///
  /// Dompet dicocokkan dengan nama bank pengirim; bila tidak ada yang cocok,
  /// formulir tetap terbuka dan pengguna memilih dompetnya sendiri.
  ///
  /// Kandidat hanya ada satu: begitu terpakai, penanda aksi yang tertinggal
  /// (mis. intent yang dikirim ulang saat aktivitas dilanjutkan) tidak boleh
  /// membuka formulir kosong.
  Future<void> _bukaCatatBank([String? id]) async {
    if (_formTerbuka || !mounted) return;

    final kandidat = await HomeWidgetService.kandidatBankMenunggu(id: id);
    if (!mounted || kandidat == null) return;

    final repo = await ref.read(walletRepositoryProvider.future);
    final dompet = await repo.watchAktif().first;
    if (!mounted) return;

    final walletId = kandidat.dompetCocok(dompet);
    // Nominal tidak ikut dicatat: debug.log berkas biasa.
    LogDebug.instance.info(
      'Kandidat bank ${kandidat.aplikasi}: ${kandidat.tipe}, dompet '
      '${walletId == null ? 'tidak cocok' : 'cocok'}.',
    );

    unawaited(
      _bukaTambah(
        awalan: AwalanTransaksi(
          nominal: kandidat.nominal,
          tipe: kandidat.tipe,
          walletId: walletId,
          catatan: kandidat.lawan,
          ragu: kandidat.ragu,
        ),
      ),
    );
  }

  /// Tombol tengah langsung membuka form catat transaksi.
  ///
  /// Sebelumnya tombol ini hanya memunculkan lembar pilihan (manual/suara/
  /// transfer). Lembar itu menambah satu ketukan tanpa menambah kemampuan:
  /// input suara sudah ada di dalam form, dan transfer punya tombol sendiri di
  /// seksi dompet Beranda.
  Future<void> _bukaTambah({AwalanTransaksi? awalan}) async {
    if (_formTerbuka || !mounted) return;

    _formTerbuka = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: awalan == null ? 'Tambah Transaksi' : 'Catat dari bank',
        ),
        builder: (_) => AddTransactionPage(awalan: awalan),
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
      labelYa: 'Keluar',
    );
    if (!keluar) return;

    // Sebelum aplikasi ditutup: kirim cadangan yang belum terkirim. Percobaan
    // ini dibatasi waktunya supaya tombol Keluar tidak terasa menggantung.
    await ref
        .read(backupOtomatisProvider)
        .jalankan()
        .timeout(const Duration(seconds: 5), onTimeout: () => false);
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Papan ketik terbuka mengubah tinggi layar; nilainya dibaca di sini supaya
    // Scaffold dibangun ulang saat status itu berubah.
    final papanKetikTerbuka = MediaQuery.viewInsetsOf(context).bottom > 0;
    // Hanya Beranda. Di Laporan tombol ini menutupi legenda donut dan daftar
    // pengeluaran terbesar saat digulir.
    final tombolTampil = !papanKetikTerbuka && _indeks == 0;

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
        // Saat papan ketik terbuka, bilah navigasi ikut naik dan tombol tambah
        // akan menutupi kolom input yang sedang diketik (mis. chat Asisten).
        // Tombol disembunyikan supaya pengetikan tidak terhadap.
        // Tombol catat hanya relevan di Beranda dan Laporan. Di Asisten dan
        // Pengaturan tombol ini tidak punya tujuan dan menutupi isi daftar.
        floatingActionButton: tombolTampil
            ? Transform.translate(
                // Tombol digeser turun tanpa mengubah titik doknya; takik
                // navigasi memakai angka yang sama supaya ikut turun.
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
              )
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: BottomAppBar(
          // Takik hanya berguna bila tombolnya ada; tanpa tombol, bilah kembali
          // menjadi persegi supaya tidak ada lekuk kosong.
          shape: tombolTampil
              ? const TakikTombol(
                  radius: _ukuranTombol / 2,
                  turun: _turunTombol,
                  margin: _marginTakik,
                )
              : null,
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
