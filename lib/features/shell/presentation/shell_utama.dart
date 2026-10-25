import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/widget_bridge/home_widget_service.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../../core/auth/google_auth_service.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/backup/pemicu_otomatis.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/lebar_konten.dart';
import '../../assistant/presentation/assistant_page.dart';
import '../../home/presentation/home_page.dart';
import '../../reports/presentation/reports_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../../transfers/presentation/transfer_form_page.dart';
import '../../../core/theme/metrics.dart';

enum _PilihanTambah { manual, suara, transfer }

/// Kerangka bawah: Beranda, Asisten, Tambah, Laporan, Pengaturan.
class ShellUtama extends ConsumerStatefulWidget {
  const ShellUtama({super.key});

  @override
  ConsumerState<ShellUtama> createState() => _ShellUtamaState();
}

class _ShellUtamaState extends ConsumerState<ShellUtama>
    with WidgetsBindingObserver {
  int _indeks = 0;
  bool _formTerbuka = false;
  StreamSubscription<Uri?>? _ketukanWidget;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pasangKetukanWidget();
    unawaited(_segarkanWidget());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_backupOtomatis());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_ketukanWidget?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_segarkanWidget());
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

  /// Backup otomatis dijalankan sekali saat aplikasi dibuka, tanpa menahan
  /// frame pertama dan tanpa mengganggu pengguna bila gagal.
  Future<void> _backupOtomatis() async {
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

  Future<void> _bukaTambah() async {
    if (_formTerbuka) return;

    final pilihan = await showModalBottomSheet<_PilihanTambah>(
      context: context,
      showDragHandle: true,
      builder: (konteks) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                0,
                Spacing.lg,
                Spacing.sm,
              ),
              child: Text(
                'Catat Transaksi',
                style: Theme.of(konteks).textTheme.titleMedium,
              ),
            ),
            _OpsiTambah(
              ikon: Icons.edit_outlined,
              judul: 'Input Manual',
              keterangan: 'Isi nominal, dompet, dan kategori sendiri',
              onTap: () => Navigator.pop(konteks, _PilihanTambah.manual),
            ),
            _OpsiTambah(
              ikon: Icons.mic_none,
              judul: 'Input Suara',
              keterangan: 'Ucapkan transaksi, lalu konfirmasi',
              onTap: () => Navigator.pop(konteks, _PilihanTambah.suara),
            ),
            _OpsiTambah(
              ikon: Icons.swap_horiz,
              judul: 'Transfer Antar Dompet',
              keterangan: 'Pindahkan dana tanpa mengubah total saldo',
              onTap: () => Navigator.pop(konteks, _PilihanTambah.transfer),
            ),
            const SizedBox(height: Spacing.sm),
          ],
        ),
      ),
    );
    if (pilihan == null || !mounted) return;

    final halaman = switch (pilihan) {
      _PilihanTambah.manual => const AddTransactionPage(),
      _PilihanTambah.suara => const AddTransactionPage(mulaiDenganSuara: true),
      _PilihanTambah.transfer => const TransferFormPage(),
    };

    _formTerbuka = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => halaman, fullscreenDialog: true),
    );
    _formTerbuka = false;
    if (mounted) unawaited(_segarkanWidget());
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      extendBody: true,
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
      floatingActionButton: FloatingActionButton(
        onPressed: _bukaTambah,
        tooltip: 'Tambah transaksi',
        // Warna eksplisit: tanpa ini tombol memakai warna surface yang tembus
        // pandang di atas konten sehingga terlihat transparan.
        backgroundColor: tema.colorScheme.primary,
        foregroundColor: tema.colorScheme.onPrimary,
        elevation: 3,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.md,
          0,
          Spacing.md,
          Spacing.md,
        ),
        child: SafeArea(
          top: false,
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(Radii.tombolTengah),
              border: Border.all(color: tema.colorScheme.outline),
            ),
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
                const SizedBox(width: 64),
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
              Icon(aktif ? ikonAktif : ikon, size: 21, color: warna),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: tema.textTheme.labelSmall?.copyWith(color: warna),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Salah satu pilihan pada lembar "Catat Transaksi".
class _OpsiTambah extends StatelessWidget {
  const _OpsiTambah({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.onTap,
  });

  final IconData ikon;
  final String judul;
  final String keterangan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: Spacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(ikon, size: 20, color: tema.colorScheme.primary),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul, style: tema.textTheme.bodyLarge),
                  Text(keterangan, style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
