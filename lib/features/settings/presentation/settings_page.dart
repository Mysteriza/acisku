import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/google_auth_service.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../wallets/presentation/wallet_form_page.dart';
import 'ai_settings_page.dart';
import 'backup_page.dart';
import 'reminder_page.dart';

/// Pengaturan aplikasi.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _biometrik = false;
  int _autoLock = 0;
  bool _muat = false;

  @override
  void initState() {
    super.initState();
    _muatPreferensi();
  }

  Future<void> _muatPreferensi() async {
    final repo = await ref.read(settingsRepositoryProvider.future);

    final tema = await repo.tema();
    if (mounted) {
      ref.read(temaProvider.notifier).state = switch (tema) {
        'terang' => ThemeMode.light,
        'gelap' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    }

    final bio = await repo.biometrikAktif();
    final lock = await repo.autoLockDetik();
    if (!mounted) return;
    setState(() {
      _biometrik = bio;
      _autoLock = lock;
      _muat = true;
    });
  }

  Future<void> _setTema(ThemeMode mode) async {
    ref.read(temaProvider.notifier).state = mode;
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setTema(switch (mode) {
      ThemeMode.light => 'terang',
      ThemeMode.dark => 'gelap',
      ThemeMode.system => 'sistem',
    });
  }

  Future<void> _setBiometrik(bool nilai) async {
    if (nilai && !await ref.read(biometricServiceProvider).tersedia()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perangkat ini belum punya biometrik terdaftar.'),
        ),
      );
      return;
    }
    setState(() => _biometrik = nilai);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBiometrikAktif(nilai);
  }

  Future<void> _setAutoLock(int detik) async {
    setState(() => _autoLock = detik);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setAutoLockDetik(detik);
  }

  Future<void> _keluar() async {
    await GoogleAuthService.instance.keluar();
    if (!mounted) return;
    ref.read(appLockProvider.notifier).kunci();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Anda sudah keluar. Data lokal tetap utuh.'),
      ),
    );
  }

  /// Satu-satunya jalan masuk Google setelah setup awal.
  ///
  /// Aplikasi tidak pernah membuka pemilih akun sendiri saat dibuka, jadi
  /// login ulang harus datang dari aksi pengguna di sini.
  Future<void> _masuk() async {
    try {
      await GoogleAuthService.instance.masuk();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Masuk sebagai ${GoogleAuthService.instance.email ?? 'akun Google'}.',
          ),
        ),
      );
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(GoogleAuthService.pesanGalat(e))));
    }
  }

  /// Menghapus data lokal, dan bila diminta juga cadangan di Drive.
  ///
  /// Penghapusan Drive bersifat best-effort: bila token tidak tersedia,
  /// data lokal tetap dihapus, dan pengguna diberi tahu bahwa cadangan Drive
  /// mungkin masih ada.
  Future<bool> _bersihkan({required bool denganDrive}) async {
    var driveBersih = false;

    if (denganDrive) {
      try {
        final token = await GoogleAuthService.instance.mintaTokenAkses();
        if (token != null) {
          final db = await ref.read(appDatabaseProvider.future);
          final layanan = BackupService(db, ref.read(backupCipherProvider));
          await layanan.hapusSemuaDiDrive(token);
          driveBersih = true;
        }
      } on Object {
        driveBersih = false;
      }
    }

    final db = await ref.read(appDatabaseProvider.future);
    await db.delete(db.savingContributions).go();
    await db.delete(db.transactions).go();
    await db.delete(db.transfers).go();
    await db.delete(db.savingGoals).go();
    await db.delete(db.categories).go();
    await db.delete(db.wallets).go();
    await db.delete(db.appMeta).go();

    await ref.read(pinHasherProvider).hapus();
    await ref
        .read(settingsRepositoryProvider.future)
        .then((repo) => repo.setTema('sistem'));

    if (denganDrive) {
      await ref.read(keyManagerProvider).hapusKunciDatabase();
      await GoogleAuthService.instance.keluar();
    }

    return driveBersih;
  }

  Future<void> _hapusAkun() async {
    final lanjut = await konfirmasiHapus(
      context,
      judul: 'Hapus akun dan seluruh data?',
      pesan:
          'Cadangan di Google Drive, seluruh transaksi, dompet, kategori, '
          'target, PIN, dan sesi login akan dihapus. Data tidak bisa '
          'dipulihkan.',
    );
    if (!lanjut || !mounted) return;

    final driveBersih = await _bersihkan(denganDrive: true);
    if (!mounted) return;

    ref.read(appLockProvider.notifier).kunci();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          driveBersih
              ? 'Akun dan seluruh data telah dihapus, termasuk cadangan di Drive.'
              : 'Data lokal terhapus, tetapi cadangan di Drive belum terhapus. '
                    'Hapus manual di drive.google.com bila perlu.',
        ),
      ),
    );
  }

  Future<void> _resetData() async {
    final lanjut = await konfirmasiHapus(
      context,
      judul: 'Reset seluruh catatan?',
      pesan:
          'Semua transaksi, dompet, kategori, dan target dihapus, tetapi akun '
          'Google dan PIN Anda tetap. Cadangan terakhir di Drive tidak '
          'disentuh.',
    );
    if (!lanjut || !mounted) return;

    await _bersihkan(denganDrive: false);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seluruh catatan telah direset.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final mode = ref.watch(temaProvider);
    final akun = GoogleAuthService.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          0,
          Spacing.lg,
          Spacing.xxl + 64,
        ),
        children: [
          // Akun
          Card(
            child: ListTile(
              leading: _AvatarAkun(
                nama: akun.nama,
                fotoUrl: akun.fotoUrl,
              ),
              title: Text(akun.nama ?? 'Belum masuk'),
              subtitle: Text(akun.email ?? 'Masuk dengan Google'),
              trailing: akun.sudahMasuk ? null : const Icon(Icons.login),
              onTap: akun.sudahMasuk ? null : _masuk,
            ),
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Tampilan', tema),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('Sistem')),
              ButtonSegment(value: ThemeMode.light, label: Text('Terang')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Gelap')),
            ],
            selected: {mode},
            onSelectionChanged: (pilihan) => _setTema(pilihan.first),
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Privasi', tema),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Buka dengan sidik jari'),
            subtitle: const Text('PIN tetap dipakai sebagai cadangan.'),
            value: _biometrik,
            onChanged: _muat ? _setBiometrik : null,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kunci otomatis'),
            subtitle: const Text('Saat aplikasi ditinggalkan.'),
            trailing: DropdownButton<int>(
              value: _autoLock,
              isDense: true,
              // DropdownButton membawa garis bawah sendiri; di sini semua
              // kontrol lain tanpa garis, jadi garis itu dibuang.
              underline: const SizedBox.shrink(),
              onChanged: _muat ? (nilai) => _setAutoLock(nilai ?? 0) : null,
              items: const [
                DropdownMenuItem(value: 0, child: Text('Segera')),
                DropdownMenuItem(value: 30, child: Text('30 detik')),
                DropdownMenuItem(value: 60, child: Text('1 menit')),
                DropdownMenuItem(value: 300, child: Text('5 menit')),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Data', tema),
          _Tautan(
            ikon: Icons.account_balance_wallet_outlined,
            judul: 'Dompet',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WalletFormPage()),
            ),
          ),
          _Tautan(
            ikon: Icons.category_outlined,
            judul: 'Kategori',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CategoryPage()),
            ),
          ),
          _Tautan(
            ikon: Icons.savings_outlined,
            judul: 'Target tabungan',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GoalFormPage()),
            ),
          ),
          _Tautan(
            ikon: Icons.backup_outlined,
            judul: 'Cadangan dan pemulihan',
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const BackupPage())),
          ),
          _Tautan(
            ikon: Icons.notifications_outlined,
            judul: 'Pengingat harian',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ReminderPage()),
            ),
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Asisten AI', tema),
          _Tautan(
            ikon: Icons.auto_awesome_outlined,
            judul: 'API key Google AI',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AiSettingsPage()),
            ),
          ),
          const SizedBox(height: Spacing.xl),

          OutlinedButton(
            onPressed: _keluar,
            child: const Text('Keluar dari akun Google'),
          ),
          const SizedBox(height: Spacing.sm),
          TextButton(
            onPressed: _resetData,
            child: Text(
              'Reset seluruh catatan',
              style: TextStyle(color: tema.colorScheme.error),
            ),
          ),
          TextButton(
            onPressed: _hapusAkun,
            child: Text(
              'Hapus akun dan seluruh data',
              style: TextStyle(color: tema.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _Judul extends StatelessWidget {
  const _Judul(this.teks, this.tema);

  final String teks;
  final ThemeData tema;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Text(teks, style: tema.textTheme.titleMedium),
    );
  }
}

class _Tautan extends StatelessWidget {
  const _Tautan({required this.ikon, required this.judul, required this.onTap});

  final IconData ikon;
  final String judul;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      // Tanpa ini ikon berdiri 8 px lebih ke dalam daripada judul seksi.
      minLeadingWidth: 0,
      horizontalTitleGap: Spacing.md,
      leading: Icon(ikon),
      title: Text(judul),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// Foto akun Google, dengan inisial sebagai pengganti bila foto kosong,
/// masih dimuat, atau gagal diambil. Sebelumnya kegagalan muat menyisakan
/// lingkaran kosong yang terlihat seperti gambar rusak.
class _AvatarAkun extends StatelessWidget {
  const _AvatarAkun({required this.nama, required this.fotoUrl});

  final String? nama;
  final String? fotoUrl;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bersih = (nama ?? '').trim();
    final inisial = bersih.isEmpty ? '?' : bersih[0].toUpperCase();

    final cadangan = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tema.colorScheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        inisial,
        style: tema.textTheme.titleMedium?.copyWith(
          color: tema.colorScheme.primary,
        ),
      ),
    );

    final url = fotoUrl;
    if (url == null || url.isEmpty) return cadangan;

    return ClipOval(
      child: Image.network(
        url,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => cadangan,
        loadingBuilder: (_, anak, kemajuan) =>
            kemajuan == null ? anak : cadangan,
      ),
    );
  }
}
