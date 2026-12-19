import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/settings/preferensi_runtime.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/notifications/notification_service.dart';
import '../../../services/permissions/izin_service.dart';
import '../../../services/widget_bridge/home_widget_service.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../wallets/presentation/wallet_page.dart';
import 'ai_settings_page.dart';
import 'backup_page.dart';
import 'debug_log_page.dart';
import 'pin_page.dart';
import 'reminder_page.dart';

/// Pengaturan aplikasi.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage>
    with WidgetsBindingObserver {
  /// Pilihan kunci otomatis, dalam detik. Lima menit sengaja tidak ada:
  /// jeda selama itu terasa seperti aplikasi yang tidak pernah mengunci.
  static const List<int> _opsiKunci = [0, 15, 30, 60, 120, 180];

  bool _biometrik = false;
  int _autoLock = 0;
  bool _muat = false;
  bool _pinAktif = false;
  bool _bacaBank = false;
  bool _debug = false;
  bool _sertakanTarget = true;
  DateTime? _terakhirBackup;

  /// Pesan kegagalan cadangan yang tidak akan pulih sendiri (mis. token
  /// dicabut). `null` berarti tidak ada masalah yang perlu ditampilkan.
  String? _backupGagal;

  /// Pengguna sedang diantar ke Pengaturan Android untuk memberi akses
  /// notifikasi; setelah kembali, sakelar disobek lagi sekali.
  bool _menungguAkses = false;

  /// Nilai tersimpan yang tidak lagi ada di daftar pilihan dipetakan ke
  /// pilihan terdekat di bawahnya. Tanpa ini, setelan lama (mis. 5 menit)
  /// membuat dropdown tidak menemukan itemnya dan halaman gagal dibangun.
  static int _kunciTerdekat(int detik) {
    if (_opsiKunci.contains(detik)) return detik;
    return _opsiKunci.lastWhere((o) => o <= detik, orElse: () => 0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muatPreferensi();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;

    if (_menungguAkses) {
      _menungguAkses = false;
      unawaited(_setBacaBank(true));
      return;
    }
    // Akses notifikasi bisa dicabut dari luar; sakelar tidak boleh terus
    // terlihat menyala saat fiturnya sebenarnya berhenti bekerja.
    if (_bacaBank) unawaited(_periksaAksesBank());
  }

  Future<void> _periksaAksesBank() async {
    final status = await IzinService().status();
    if (!mounted || status == null || status.aksesNotifikasi) return;

    await _simpanBacaBank(false);
    LogDebug.instance.peringatan(
      'Akses notifikasi dicabut; pembacaan bank mati.',
    );
    if (!mounted) return;
    setState(() => _bacaBank = false);
  }

  /// Menyimpan sakelar ke database **dan** ke tempat yang dibaca Android.
  ///
  /// Database yang dicadangkan; penyimpanan widget yang dibaca
  /// `NotifikasiBankService`. Keduanya harus berisi nilai yang sama.
  Future<void> _simpanBacaBank(bool nilai) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBacaBankAktif(nilai);
    await HomeWidgetService.setBacaBank(nilai);
  }

  Future<void> _setBacaBank(bool nilai) async {
    if (!nilai) {
      await _simpanBacaBank(false);
      LogDebug.instance.info('Baca notifikasi bank dimatikan.');
      if (mounted) setState(() => _bacaBank = false);
      return;
    }

    final izin = IzinService();
    final status = await izin.status();
    if (status?.aksesNotifikasi != true) {
      // Akses notifikasi tidak punya dialog izin, jadi pengguna diantar ke
      // layar Pengaturan Android. Sakelar dinyalakan setelah akses diberikan.
      _menungguAkses = await izin.bukaAksesNotifikasi();
      if (!mounted) return;
      if (!_menungguAkses) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Layar akses notifikasi tidak bisa dibuka.'),
          ),
        );
      }
      return;
    }

    await _simpanBacaBank(true);
    LogDebug.instance.info('Baca notifikasi bank dinyalakan.');
    if (mounted) setState(() => _bacaBank = true);
  }

  Future<void> _setDebug(bool nilai) async {
    await LogDebug.instance.setAktif(nilai);
    await HomeWidgetService.setDebugAktif(LogDebug.instance.aktif);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setDebugAktif(LogDebug.instance.aktif);
    if (!mounted) return;
    setState(() => _debug = LogDebug.instance.aktif);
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
    final tersimpan = await repo.autoLockDetik();
    final lock = _kunciTerdekat(tersimpan);
    // Setelan lama dirapikan sekali di sini, supaya nilai tersimpan selalu
    // sama dengan salah satu pilihan yang ditampilkan.
    if (lock != tersimpan) await repo.setAutoLockDetik(lock);
    final terakhirBackup = await repo.backupTerakhir();
    final gagalBackup = await repo.backupGagal();
    final pinAktif = await ref.read(pinHasherProvider).sudahDiatur();
    final sertakanTarget = await repo.sertakanTargetDiTotal();
    ref.read(sertakanTargetTotalProvider.notifier).state = sertakanTarget;

    // Nilai dari database disalin ke sisi Android dulu, lalu dibaca kembali:
    // itulah sumber kebenaran, termasuk sesudah pemulihan cadangan.
    await terapkanSakelarAndroid(ref);
    final bacaBank = await repo.bacaBankAktif();
    final debug = await repo.debugAktif();
    if (!mounted) return;
    setState(() {
      _biometrik = bio;
      _autoLock = lock;
      _terakhirBackup = terakhirBackup;
      _backupGagal = gagalBackup?.pesan;
      _pinAktif = pinAktif;
      _bacaBank = bacaBank;
      _debug = debug;
      _sertakanTarget = sertakanTarget;
      _muat = true;
    });
  }

  Future<void> _setSertakanTarget(bool nilai) async {
    LogDebug.instance.info(
      '[setelan] target tabungan di Total Saldo: ${nilai ? 'ya' : 'tidak'}.',
    );
    setState(() => _sertakanTarget = nilai);
    ref.read(sertakanTargetTotalProvider.notifier).state = nilai;
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setSertakanTargetDiTotal(nilai);
    await sinkronkanWidget(ref);
  }

  Future<void> _setTema(ThemeMode mode) async {
    LogDebug.instance.info('[setelan] tema ${mode.name}.');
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
    LogDebug.instance.info('[setelan] biometrik ${nilai ? 'nyala' : 'mati'}.');
    setState(() => _biometrik = nilai);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBiometrikAktif(nilai);
  }

  Future<void> _setAutoLock(int detik) async {
    LogDebug.instance.info('[setelan] kunci otomatis $detik detik.');
    setState(() => _autoLock = detik);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setAutoLockDetik(detik);
  }

  /// Menghapus isi database lokal.
  ///
  /// Cadangan di server tidak ikut dihapus: server tidak menyediakan endpoint
  /// hapus, dan cadangan lama otomatis berganti sendiri saat pengguna kembali
  /// mencatat transaksi.
  Future<void> _bersihkan({required bool denganKunci}) async {
    final db = await ref.read(appDatabaseProvider.future);
    // Satu transaksi untuk seluruh tabel. Sebelumnya tujuh `delete` terpisah:
    // proses yang mati di antaranya meninggalkan setoran terhapus sementara
    // transaksinya masih ada, dan saldo dompet menjadi salah permanen.
    await db.hapusSeluruhData();

    await ref.read(pinHasherProvider).hapus();
    await ref
        .read(settingsRepositoryProvider.future)
        .then((repo) => repo.setTema('sistem'));
    ref.read(sertakanTargetTotalProvider.notifier).state = true;

    // Jadwal notifikasi hidup di sistem, bukan di database: tanpa ini pengingat
    // lama tetap berbunyi walau daftarnya sudah ikut terhapus.
    await NotificationService().jadwalkanDaftar(const []);

    if (denganKunci) {
      // Kunci dan berkasnya harus pergi bersama. Berkas yang tertinggal dengan
      // kunci baru tidak akan pernah bisa dibuka, dan aplikasi akan gagal
      // membuka database setiap kali dijalankan.
      await db.close();
      await ref.read(keyManagerProvider).hapusKunciDatabase();
      await hapusBerkasDatabase();
    }

    // Koneksi lama sudah tidak sah (berkasnya dihapus atau isinya dikosongkan),
    // jadi semua provider dibuang dan gerbang aplikasi memeriksa ulang dari awal.
    ref.invalidate(appDatabaseProvider);
    ref.read(pembaruanKeamananProvider.notifier).state++;
    ref.read(navigatorKeyProvider).currentState?.popUntil((r) => r.isFirst);
  }

  Future<void> _hapusAkun() async {
    final lanjut = await konfirmasiHapus(
      context,
      judul: 'Hapus seluruh data Acisku?',
      pesan:
          'Seluruh transaksi, dompet, kategori, target, PIN, dan kunci '
          'database di perangkat ini akan dihapus. Cadangan yang sudah '
          'terkirim ke server tetap ada, jadi data masih bisa dipulihkan.',
    );
    if (!lanjut || !mounted) return;

    await _bersihkan(denganKunci: true);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Data di perangkat telah dihapus. Cadangan di server tidak ikut '
          'terhapus.',
        ),
      ),
    );
  }

  Future<void> _resetData() async {
    final lanjut = await konfirmasiHapus(
      context,
      judul: 'Reset seluruh catatan?',
      pesan:
          'Semua transaksi, dompet, kategori, dan target dihapus, tetapi PIN '
          'tetap. Cadangan terakhir di server tidak disentuh.',
    );
    if (!lanjut || !mounted) return;

    await _bersihkan(denganKunci: false);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seluruh catatan telah direset.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final mode = ref.watch(temaProvider);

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
          _Tautan(
            ikon: Icons.pin_outlined,
            judul: 'PIN aplikasi',
            keterangan: _pinAktif
                ? 'Aktif · bisa diganti atau dimatikan'
                : 'Tidak aktif · Acisku terbuka tanpa kunci',
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'PIN aplikasi'),
                  builder: (_) => const PinPage(),
                ),
              );
              if (mounted) await _muatPreferensi();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            // Warna teks ditulis eksplisit: sakelar yang nonaktif membuat
            // ListTile meredupkan teksnya sampai sulit dibaca, padahal
            // keterangannya justru yang menjelaskan cara mengaktifkannya.
            title: Text(
              'Buka dengan sidik jari',
              style: tema.textTheme.bodyMedium,
            ),
            subtitle: Text(
              _pinAktif
                  ? 'PIN tetap dipakai sebagai cadangan.'
                  : 'Aktifkan PIN dulu untuk memakai sidik jari.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            value: _biometrik,
            onChanged: _muat && _pinAktif ? _setBiometrik : null,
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
                DropdownMenuItem(value: 15, child: Text('15 detik')),
                DropdownMenuItem(value: 30, child: Text('30 detik')),
                DropdownMenuItem(value: 60, child: Text('1 menit')),
                DropdownMenuItem(value: 120, child: Text('2 menit')),
                DropdownMenuItem(value: 180, child: Text('3 menit')),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Perhitungan', tema),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hitung tabungan di Total Saldo'),
            subtitle: Text(
              _sertakanTarget
                  ? 'Saldo target tabungan ikut dijumlahkan, seperti dompet.'
                  : 'Total hanya dari saldo dompet.',
            ),
            value: _sertakanTarget,
            onChanged: _muat ? _setSertakanTarget : null,
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Data', tema),
          _Tautan(
            ikon: Icons.account_balance_wallet_outlined,
            judul: 'Dompet',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Dompet'),
                builder: (_) => const WalletPage(),
              ),
            ),
          ),
          _Tautan(
            ikon: Icons.category_outlined,
            judul: 'Kategori',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Kategori'),
                builder: (_) => const CategoryPage(),
              ),
            ),
          ),
          _Tautan(
            ikon: Icons.savings_outlined,
            judul: 'Target tabungan',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Target tabungan'),
                builder: (_) => const GoalFormPage(),
              ),
            ),
          ),
          _Tautan(
            ikon: Icons.backup_outlined,
            judul: 'Cadangan dan pemulihan',
            // Kegagalan permanen didahulukan: "terakhir backup 3 hari lalu"
            // terdengar normal, padahal sejak itu setiap cadangan ditolak.
            keterangan: _backupGagal != null
                ? 'Cadangan gagal: $_backupGagal'
                : _terakhirBackup == null
                ? 'Belum pernah backup ke cloud'
                : 'Terakhir backup: '
                      '${formatTanggalLengkap(_terakhirBackup!)} · '
                      '${formatJam(_terakhirBackup!)}',
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'Cadangan'),
                  builder: (_) => const BackupPage(),
                ),
              );
              // Waktu cadangan bisa berubah dari halaman itu.
              if (mounted) await _muatPreferensi();
            },
          ),
          _Tautan(
            ikon: Icons.notifications_outlined,
            judul: 'Pengingat harian',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Pengingat'),
                builder: (_) => const ReminderPage(),
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Baca notifikasi bank'),
            subtitle: Text(
              _bacaBank
                  ? 'Transaksi Jago dan BRI ditawarkan untuk dicatat.'
                  : 'Tawarkan pencatatan dari notifikasi Jago dan BRI.',
            ),
            value: _bacaBank,
            onChanged: _muat ? _setBacaBank : null,
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Lanjutan', tema),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mode debugging'),
            subtitle: const Text(
              'Catat setiap kejadian dan galat ke debug.log. Matikan untuk '
              'pemakaian sehari-hari.',
            ),
            value: _debug,
            onChanged: _setDebug,
          ),
          _Tautan(
            ikon: Icons.bug_report_outlined,
            judul: 'Log debug',
            keterangan: _debug
                ? 'Terbuka untuk dibaca dan disalin'
                : 'Nyalakan Mode debugging untuk mulai mencatat',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Log debug'),
                builder: (_) => const DebugLogPage(),
              ),
            ),
          ),
          const SizedBox(height: Spacing.lg),

          _Judul('Asisten AI', tema),
          _Tautan(
            ikon: Icons.auto_awesome_outlined,
            judul: 'Sumber AI',
            keterangan: 'Google AI, Groq, OpenRouter, DeepSeek',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Sumber AI'),
                builder: (_) => const AiSettingsPage(),
              ),
            ),
          ),
          const SizedBox(height: Spacing.xl),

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
              'Hapus seluruh data dan cadangan',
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
  const _Tautan({
    required this.ikon,
    required this.judul,
    required this.onTap,
    this.keterangan,
  });

  final IconData ikon;
  final String judul;
  final String? keterangan;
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
      subtitle: keterangan == null ? null : Text(keterangan!),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
