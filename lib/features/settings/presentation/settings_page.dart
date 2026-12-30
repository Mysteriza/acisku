import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/auto_backup.dart';
import '../../../core/db/app_database.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/settings/runtime_preferences.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/biometric_switch.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/notifications/notification_service.dart';
import '../../../services/permissions/permission_service.dart';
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

/// Application settings.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage>
    with WidgetsBindingObserver {
  /// Auto lock selection, in seconds. Five minutes deliberately missing:
  /// a pause that long feels like the app never locks.
  static const List<int> _optionsKey = [0, 15, 30, 60, 120, 180];

  bool _biometric = false;
  int _autoLock = 0;
  bool _load = false;
  bool _pinActive = false;
  bool _readBank = false;
  bool _debug = false;
  bool _includeTarget = true;
  DateTime? _lastBackup;
  DateTime? _lastLocalBackup;
  String _backupDestination = 'cloud';
  bool _hasLocalFolder = false;

  /// Backup failure messages that will not restore themselves (e.g. token
  /// revoked). `null` means there are no issues to display.
  String? _backupFailed;

  /// Automatic backup is inactive (e.g. PIN inactive or token missing).
  String? _backupBlocked;

  /// Users are being taken to Android Settings to grant access
  /// notification; after returning, the switch was torn again once.
  bool _waitingAccess = false;

  /// Stored values that are no longer in the selection list are mapped to
  /// nearest option below it. Without this, long settings (e.g. 5 minutes)
  /// makes the dropdown not find its item and the page fails to build.
  static int _keyNearest(int second) {
    if (_optionsKey.contains(second)) return second;
    return _optionsKey.lastWhere((o) => o <= second, orElse: () => 0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPreferences();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;

    if (_waitingAccess) {
      _waitingAccess = false;
      unawaited(_setReadBank(true));
      return;
    }
    // Notification access can be revoked from outside; the switch should not stay on
    // appears to be on when the feature actually stops working.
    if (_readBank) unawaited(_checkAccessBank());
  }

  Future<void> _checkAccessBank() async {
    final status = await PermissionService().status();
    if (!mounted || status == null || status.accessNotification) return;

    await _saveReadBank(false);
    AppLog.instance.warning(AppLogArea.settings, 'bank_access_revoked');
    if (!mounted) return;
    setState(() => _readBank = false);
  }

  /// Saves the switch to the database **and** to where Android reads it.
  ///
  /// Backed up database; storage of read widgets
  /// `BankNotificationService`. Both must contain the same value.
  Future<void> _saveReadBank(bool value) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setReadBankActive(value);
    await HomeWidgetService.setReadBank(value);
  }

  Future<void> _setReadBank(bool value) async {
    if (!value) {
      await _saveReadBank(false);
      AppLog.instance.info(AppLogArea.settings, 'bank_reader_disabled');
      if (mounted) setState(() => _readBank = false);
      return;
    }

    final permission = PermissionService();
    final status = await permission.status();
    if (status?.accessNotification != true) {
      // Notification access has no permission dialog, so users are taken to
      // Android Settings screen. The switch is turned on once access is granted.
      _waitingAccess = await permission.openAccessNotification();
      if (!mounted) return;
      if (!_waitingAccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Layar akses notifikasi tidak bisa dibuka.'),
          ),
        );
      }
      return;
    }

    await _saveReadBank(true);
    AppLog.instance.info(AppLogArea.settings, 'bank_reader_enabled');
    if (mounted) setState(() => _readBank = true);
  }

  Future<void> _setDebug(bool value) async {
    await AppLog.instance.setActive(value);
    await HomeWidgetService.setDebugActive(AppLog.instance.active);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setDebugActive(AppLog.instance.active);
    if (!mounted) return;
    setState(() => _debug = AppLog.instance.active);
  }

  Future<void> _loadPreferences() async {
    final repo = await ref.read(settingsRepositoryProvider.future);

    final value = await repo.theme();
    if (mounted) {
      ref.read(themeProvider.notifier).state = themeModeFrom(value);
    }

    var bio = await repo.biometricActive();
    final saved = await repo.autoLockSecond();
    final lock = _keyNearest(saved);
    // Old settings are tidied up once here, so that the values are always saved
    // the same as one of the options displayed.
    if (lock != saved) await repo.setAutoLockSecond(lock);
    final lastBackup = await repo.backupLast();
    final lastLocalBackup = await repo.localBackupLast();
    final destination = await repo.backupDestination();
    final localFolder = await repo.localBackupFolder();
    final failedBackup = await repo.backupFailed();
    final blockedBackup = await repo.backupBlocked();
    final pinActive = await ref.read(pinHasherProvider).isConfigured();
    // Biometric unlock without an active PIN is invalid. Clear stale values
    // so the switch always reflects the real PIN prerequisite.
    if (!pinActive && bio) {
      await repo.setBiometricActive(false);
      bio = false;
    }
    final includeTargets = await repo.includeTargetsInTotal();
    ref.read(includeTargetsInTotalProvider.notifier).state = includeTargets;

    // The values from the database are copied to the Android side first, then read back:
    // that's the source of truth, including after backup restore.
    await applySwitchAndroid(ref);
    final readBank = await repo.readBankActive();
    final debug = await repo.debugActive();
    if (!mounted) return;
    setState(() {
      _biometric = bio;
      _autoLock = lock;
      _lastBackup = lastBackup;
      _lastLocalBackup = lastLocalBackup;
      _backupDestination = destination;
      _hasLocalFolder = localFolder != null && localFolder.isNotEmpty;
      _backupFailed = failedBackup?.message;
      _backupBlocked = blockedBackup;
      _pinActive = pinActive;
      _readBank = readBank;
      _debug = debug;
      _includeTarget = includeTargets;
      _load = true;
    });
  }

  Future<void> _setIncludeTarget(bool value) async {
    AppLog.instance.info(
      AppLogArea.settings,
      'include_targets_changed',
      fields: {'active': value},
    );
    setState(() => _includeTarget = value);
    ref.read(includeTargetsInTotalProvider.notifier).state = value;
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setIncludeTargetsInTotal(value);
    await syncWidget(ref);
  }

  Future<void> _setTheme(ThemeMode mode) async {
    AppLog.instance.info(
      AppLogArea.settings,
      'theme_changed',
      fields: {'mode': mode.name},
    );
    ref.read(themeProvider.notifier).state = mode;
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setTheme(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> _setBiometric(bool value) async {
    if (value && !_pinActive) return;
    AppLog.instance.info(
      AppLogArea.settings,
      'biometric_changed',
      fields: {'active': value},
    );
    if (mounted) setState(() => _biometric = value);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBiometricActive(value);
  }

  Future<void> _setAutoLock(int second) async {
    AppLog.instance.info(
      AppLogArea.settings,
      'auto_lock_changed',
      fields: {'duration_s': second},
    );
    setState(() => _autoLock = second);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setAutoLockSecond(second);
  }

  /// Delete the contents of the local database.
  ///
  /// Backups on the server are not deleted: the server does not provide an endpoint
  /// delete it, and the old backup automatically replaces itself when the user returns
  /// record transactions.
  Future<void> _cleanit({required bool deleteFile}) async {
    final db = await ref.read(appDatabaseProvider.future);
    // One transaction for the entire table. Previously seven separate `delete`:
    // dead processes in between leave deposits temporarily deleted
    // the transaction still exists, and the wallet balance is permanently incorrect.
    await db.deleteEntireData();

    await ref.read(pinHasherProvider).delete();
    ref.read(backupKeyProvider.notifier).forget();
    await ref
        .read(settingsRepositoryProvider.future)
        .then((repo) => repo.setTheme('system'));
    ref.read(includeTargetsInTotalProvider.notifier).state = true;

    // The notification schedule lives in the system, not in the database: without this a reminder
    // It keeps ringing for a long time even though the list has been deleted.
    await NotificationService().scheduleitList(const []);

    if (deleteFile) {
      await db.close();
      await deleteFileDatabase();
    }

    // The old connection is no longer valid (its files were deleted or its contents were emptied),
    // so all providers are discarded and the application gateway rechecks from the beginning.
    ref.read(backupAutomaticallyProvider).notifyDataChanged();
    ref.invalidate(appDatabaseProvider);
    ref.read(updateSecurityProvider.notifier).state++;
    ref.read(navigatorKeyProvider).currentState?.popUntil((r) => r.isFirst);
  }

  Future<void> _deleteAccount() async {
    final next = await confirmDelete(
      context,
      title: 'Hapus seluruh data Acisku?',
      message:
          'Seluruh transaksi, dompet, kategori, target, PIN, dan data lokal '
          'di perangkat ini akan dihapus. Cadangan yang sudah terkirim ke '
          'server tetap ada, jadi data masih bisa dipulihkan.',
    );
    if (!next || !mounted) return;

    await _cleanit(deleteFile: true);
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
    final next = await confirmDelete(
      context,
      title: 'Reset seluruh catatan?',
      message:
          'Semua transaksi, dompet, kategori, dan target dihapus, tetapi PIN '
          'tetap. Cadangan terakhir di server tidak disentuh.',
    );
    if (!next || !mounted) return;

    await _cleanit(deleteFile: false);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seluruh catatan telah direset.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final scheme = themeData.colorScheme;
    final mode = ref.watch(themeProvider);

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
          _SettingsGroup(
            title: 'Tampilan',
            subtitle: 'Atur tema terang, gelap, atau ikuti sistem',
            icon: Icons.palette_outlined,
            children: [
              Padding(
                padding: const EdgeInsets.all(Spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tema aplikasi',
                      style: themeData.textTheme.titleSmall,
                    ),
                    const SizedBox(height: Spacing.sm),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Sistem'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Terang'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Gelap'),
                        ),
                      ],
                      selected: {mode},
                      onSelectionChanged: (option) => _setTheme(option.first),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xl),

          _SettingsGroup(
            title: 'Keamanan',
            subtitle: 'Kunci aplikasi dan pembukaan dengan sidik jari',
            icon: Icons.shield_outlined,
            children: [
              _Link(
                icon: Icons.pin_outlined,
                title: 'PIN aplikasi',
                description: _pinActive
                    ? 'Aktif · bisa diganti atau dimatikan'
                    : 'Tidak aktif · Acisku terbuka tanpa kunci',
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'PIN aplikasi'),
                      builder: (_) => const PinPage(),
                    ),
                  );
                  if (mounted) await _loadPreferences();
                },
              ),
              BiometricSwitchTile(
                pinActive: _pinActive,
                value: _pinActive && _biometric,
                enabled: _load,
                onChanged: _setBiometric,
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                ),
                leading: Icon(
                  Icons.timer_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                title: const Text('Kunci otomatis'),
                subtitle: const Text('Saat aplikasi ditinggalkan.'),
                trailing: DropdownButton<int>(
                  value: _autoLock,
                  isDense: true,
                  // DropdownButton carries its own underscore; here all
                  // the other control is without a line, so the line is discarded.
                  underline: const SizedBox.shrink(),
                  onChanged: _load ? (value) => _setAutoLock(value ?? 0) : null,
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
            ],
          ),
          const SizedBox(height: Spacing.xl),

          _SettingsGroup(
            title: 'Perhitungan',
            subtitle: 'Cara Total Saldo dihitung',
            icon: Icons.calculate_outlined,
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                ),
                secondary: Icon(
                  Icons.savings_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                title: const Text('Hitung tabungan di Total Saldo'),
                subtitle: Text(
                  _includeTarget
                      ? 'Saldo target tabungan ikut dijumlahkan, seperti dompet.'
                      : 'Total hanya dari saldo dompet.',
                ),
                value: _includeTarget,
                onChanged: _load ? _setIncludeTarget : null,
              ),
            ],
          ),
          const SizedBox(height: Spacing.xl),

          _SettingsGroup(
            title: 'Data',
            subtitle: 'Kelola catatan, cadangan, dan pengingat',
            icon: Icons.inventory_2_outlined,
            children: [
              _Link(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Dompet',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Dompet'),
                    builder: (_) => const WalletPage(),
                  ),
                ),
              ),
              _Link(
                icon: Icons.category_outlined,
                title: 'Kategori',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Kategori'),
                    builder: (_) => const CategoryPage(),
                  ),
                ),
              ),
              _Link(
                icon: Icons.savings_outlined,
                title: 'Target tabungan',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Target tabungan'),
                    builder: (_) => const GoalFormPage(),
                  ),
                ),
              ),
              _Link(
                icon: Icons.backup_outlined,
                title: 'Cadangan dan pemulihan',
                // Permanent failure takes precedence: "last backup 3 days ago"
                // sounds normal, but since then every backup has been rejected.
                description: _backupBlocked != null
                    ? 'Otomatis nonaktif: $_backupBlocked'
                    : _backupFailed != null
                    ? 'Cadangan gagal: $_backupFailed'
                    : _backupDestination == 'local'
                    ? !_hasLocalFolder
                          ? 'Cadangan lokal: folder belum dipilih'
                          : _lastLocalBackup == null
                          ? 'Belum pernah backup lokal'
                          : 'Terakhir backup lokal: '
                                '${formatDateComplete(_lastLocalBackup!)} · '
                                '${formatHour(_lastLocalBackup!)}'
                    : _lastBackup == null
                    ? 'Belum pernah backup ke cloud'
                    : 'Terakhir backup: '
                          '${formatDateComplete(_lastBackup!)} · '
                          '${formatHour(_lastBackup!)}',
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'Cadangan'),
                      builder: (_) => const BackupPage(),
                    ),
                  );
                  // Reserve times may change from that page.
                  if (mounted) await _loadPreferences();
                },
              ),
              _Link(
                icon: Icons.notifications_outlined,
                title: 'Pengingat harian',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Pengingat'),
                    builder: (_) => const ReminderPage(),
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                ),
                secondary: Icon(
                  Icons.notifications_active_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                title: const Text('Baca notifikasi bank'),
                subtitle: Text(
                  _readBank
                      ? 'Transaksi Jago dan BRI ditawarkan untuk dicatat.'
                      : 'Tawarkan pencatatan dari notifikasi Jago dan BRI.',
                ),
                value: _readBank,
                onChanged: _load ? _setReadBank : null,
              ),
            ],
          ),
          const SizedBox(height: Spacing.xl),

          _SettingsGroup(
            title: 'Lanjutan',
            subtitle: 'Alat bantu dan pemeriksaan masalah',
            icon: Icons.tune_outlined,
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                ),
                secondary: Icon(
                  Icons.bug_report_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                title: const Text('Mode debugging'),
                subtitle: const Text(
                  'Catat setiap kejadian dan galat ke debug.log. Matikan untuk '
                  'pemakaian sehari-hari.',
                ),
                value: _debug,
                onChanged: _setDebug,
              ),
              _Link(
                icon: Icons.article_outlined,
                title: 'Log debug',
                description: _debug
                    ? 'Terbuka untuk dibaca dan disalin'
                    : 'Nyalakan Mode debugging untuk mulai mencatat',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Log debug'),
                    builder: (_) => const DebugLogPage(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xl),

          _SettingsGroup(
            title: 'Asisten AI',
            subtitle: 'Sumber layanan untuk menjawab pertanyaan keuangan',
            icon: Icons.auto_awesome_outlined,
            children: [
              _Link(
                icon: Icons.auto_awesome_outlined,
                title: 'Sumber AI',
                description: 'Google AI, Groq, OpenRouter, DeepSeek',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Sumber AI'),
                    builder: (_) => const AiSettingsPage(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xl),

          _SettingsGroup(
            title: 'Hapus data',
            subtitle: 'Tindakan berikut tidak bisa dibatalkan',
            icon: Icons.delete_outline,
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                ),
                leading: Icon(Icons.restart_alt, color: scheme.error),
                title: Text(
                  'Reset seluruh catatan',
                  style: TextStyle(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _resetData,
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                ),
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: scheme.error,
                ),
                title: Text(
                  'Hapus seluruh data di perangkat',
                  style: TextStyle(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _deleteAccount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(title: title, subtitle: subtitle, icon: icon),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    indent: Spacing.md,
                    endIndent: Spacing.md,
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.title,
    required this.onTap,
    this.description,
  });

  final IconData icon;
  final String title;
  final String? description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      minLeadingWidth: 24,
      horizontalTitleGap: Spacing.md,
      leading: Icon(icon, color: themeData.colorScheme.onSurfaceVariant),
      title: Text(title),
      subtitle: description == null ? null : Text(description!),
      trailing: Icon(
        Icons.chevron_right,
        color: themeData.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
