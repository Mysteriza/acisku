import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/settings/runtime_preferences.dart';
import '../../../core/theme/metrics.dart';
import '../../shell/presentation/main_shell.dart';
import 'lock_page.dart';
import 'permission_page.dart';
import 'pin_setup_page.dart';
import 'restore_initial_page.dart';
import 'token_page.dart';

enum _Stage {
  loading,
  error,
  broken,
  locked,
  createPin,
  restore,
  permission,
  backup,
  ready,
}

/// The main gateway to the application.
///
/// The order: lock (PIN or fingerprint) → app. No splash and
/// no account login: the first screen drawn is the lock screen, so
/// there is no "checking" stage to be held back.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate>
    with WidgetsBindingObserver {
  /// The first screen is a neutral stage, not a lock screen. New PIN status
  /// known after secure storage read; if the lock screen is drawn
  /// first, the new installation had time to see a few key pages
  /// seconds before being thrown into creating a PIN.
  _Stage _stage = _Stage.loading;
  bool _pinAvailable = false;

  /// Onboarding status and permissions are read once upon opening, then used
  /// to disconnect the stage after the lock screen opens.
  bool _onboardingDone = false;
  bool _permissionNotYetRequested = false;

  /// When the user leaves the app, and the lock timer according to the settings
  /// "Auto lock". Both are used together: timer locks for
  /// the application is still in the background, the time difference is still the determining factor
  /// the application returns (the timer can be frozen by the system when the process is frozen).
  DateTime? _outflowOn;
  Duration _pauseKey = Duration.zero;
  Timer? _timerKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    _timerKey?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Noted before the gate: background activity still needs to be visible
    // even if the application is locked or the PIN is not active.
    LogDebug.instance.info('[siklus] ${_nameStatus(state)}');

    // Only valid as long as the application is open. If the stage is `terkunci`,
    // don't touch anything: reassigning the same stage will build
    // New LockPage, and it resets the count of fingerprint attempts so
    // the dialogue is asked to repeat itself endlessly.
    if (!_pinAvailable || !mounted || _stage != _Stage.ready) return;

    switch (state) {
      case AppLifecycleState.paused:
        _outflowOn = DateTime.now();
        _timerKey?.cancel();
        unawaited(_scheduleitKey());
      case AppLifecycleState.resumed:
        _timerKey?.cancel();
        unawaited(_momentBack());
      default:
        break;
    }
  }

  static String _nameStatus(AppLifecycleState state) => switch (state) {
    AppLifecycleState.resumed => 'aplikasi ke depan',
    AppLifecycleState.inactive => 'aplikasi tidak aktif',
    AppLifecycleState.paused => 'aplikasi ke latar',
    AppLifecycleState.hidden => 'aplikasi tersembunyi',
    AppLifecycleState.detached => 'aplikasi dilepas',
  };

  /// The "Auto lock" setting is read when needed, so change it in
  /// Settings take effect immediately without needing to reopen the app.
  Future<Duration> _readPause() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    return Duration(seconds: await repo.autoLockSecond());
  }

  Future<void> _scheduleitKey() async {
    // This time stamp is what differentiates valid exit sessions from
    // completed: the user can return before the settings have finished reading.
    final outflow = _outflowOn;
    final pause = await _readPause();
    _pauseKey = pause;
    if (!mounted || outflow == null || outflow != _outflowOn) return;

    if (pause <= Duration.zero) {
      LogDebug.instance.info('[kunci] jeda nol, terkunci saat ditinggalkan.');
      _lockNow();
      return;
    }
    LogDebug.instance.info(
      '[kunci] dijadwalkan dalam ${pause.inSeconds} detik.',
    );
    _timerKey = Timer(pause, () {
      if (_outflowOn != outflow) return;
      _lockNow();
    });
  }

  Future<void> _momentBack() async {
    final outflow = _outflowOn;
    _outflowOn = null;
    if (outflow == null || !mounted) return;

    final pause = _pauseKey > Duration.zero ? _pauseKey : await _readPause();
    if (!mounted || _stage != _Stage.ready) return;

    final keyRepeat = necessaryKeyRepeat(
      pause: pause,
      outflowOn: outflow,
      backOn: DateTime.now(),
    );
    LogDebug.instance.info(
      '[kunci] kembali setelah ${DateTime.now().difference(outflow).inSeconds} '
      'detik, ${keyRepeat ? 'terkunci' : 'tetap terbuka'}.',
    );
    if (keyRepeat) _lockNow();
  }

  void _lockNow() {
    if (!mounted || _stage != _Stage.ready) return;
    LogDebug.instance.info(
      '[kunci] terkunci, halaman di atas Beranda ditutup.',
    );
    // The backup key is only alive as long as the session is open; once the app is locked,
    // the key is discarded and the PIN will be requested again when backing up.
    ref.read(backupKeyProvider.notifier).forget();
    // Close any pages piled up on top of Home. Lock screen
    // replaces only the Homepage content, while other forms and pages
    // is on it in the root navigator — without this the lock screen can
    // closed page that is still open.
    ref.read(navigatorKeyProvider).currentState?.popUntil((r) => r.isFirst);
    setState(() => _stage = _Stage.locked);
  }

  Future<void> _check() async {
    final pinAvailable = await ref.read(pinHasherProvider).isConfigured();
    _pinAvailable = pinAvailable;

    try {
      final repo = await ref.read(settingsRepositoryProvider.future);
      _onboardingDone = await repo.onboardingDone();
      _permissionNotYetRequested = !await repo.permissionRequested();
    } on DatabaseException {
      // The database file exists but cannot be opened — the key in Keystore is lost
      // (e.g. app data restored from another device, or lock removed
      // without the file). Without this screen the application only displays the page
      // empty with no way out.
      if (!mounted) return;
      setState(() => _stage = _Stage.error);
      return;
    } on DatabaseBrokenFailure {
      // The keys match, but the file contents are inconsistent. The reasons are different from
      // case above, so the message is also different: the data is still in the cloud
      // and can be recovered, not lost with the key.
      if (!mounted) return;
      setState(() => _stage = _Stage.broken);
      return;
    }

    // Saved preferences are applied as early as possible so that the first screen
    // already uses user options, including Total Balance calculation.
    await loadPreferencesSaved(ref);

    if (!mounted) return;
    // Already have a PIN: the lock screen is the correct stage. Don't have a PIN yet
    // onboarding is not complete: new installation, go straight to PIN creation.
    // Completed onboarding without a PIN (PIN skipped) opens the application
    // straight away, because there is no lock that needs to be opened.
    setState(() {
      if (!pinAvailable && !_onboardingDone) {
        _stage = _Stage.createPin;
      } else if (!pinAvailable) {
        _stage = _Stage.ready;
      } else {
        _stage = _Stage.locked;
      }
    });
  }

  /// Recheck all conditions after data or PIN changes
  /// Settings (reset notes, delete all data, change/turn off PIN).
  Future<void> _checkRepeat() async {
    if (!mounted) return;
    _timerKey?.cancel();
    _outflowOn = null;
    setState(() => _stage = _Stage.loading);
    await _check();
  }

  /// Discards unreadable databases, then rebuilds from scratch.
  ///
  /// Local data cannot be saved anymore (the key is lost), however
  /// backups in the cloud can still be restored in the next onboarding step.
  Future<void> _startFromEmpty() async {
    setState(() => _stage = _Stage.loading);
    await ref.read(keyManagerProvider).deleteKeyDatabase();
    await _closeAndDeleteFile();
    await _check();
  }

  /// Remove corrupted files without touching keys in Keystore.
  ///
  /// The key still matches the **new** file, so no need to regenerate it.
  /// Old data remains unsaved, and recovery from backup is ongoing
  /// as usual after the user opens the application with his PIN.
  Future<void> _deleteDataBroken() async {
    setState(() => _stage = _Stage.loading);
    await _closeAndDeleteFile();
    await _check();
  }

  /// Close the connection first, then delete the files.
  ///
  /// The order is important: delete files that are still in use on a live connection
  /// just removing the name, while the connection can still be regenerated
  /// `-wal`/`-shm` in the path that now belongs to the new database. Close first
  /// ensures that no authors remain when the file is discarded.
  Future<void> _closeAndDeleteFile() async {
    try {
      final db = await ref.read(appDatabaseProvider.future);
      await db.close();
    } on Object {
      // The database can't be opened (that's the reason this screen appears), so
      // no connections need to be closed.
    }
    await deleteFileDatabase();
    ref.invalidate(appDatabaseProvider);
  }

  void _afterOpen() {
    LogDebug.instance.info('[kunci] terbuka.');
    // The pending lock (timer) is cancelled: the application is already open, so
    // should not lock again just because of the remaining time from the previous session.
    _timerKey?.cancel();
    _outflowOn = null;
    // System permissions are requested only once, once the app is completely open.
    setState(
      () => _stage = _permissionNotYetRequested
          ? _Stage.permission
          : _Stage.ready,
    );
  }

  void _afterPin() {
    _pinAvailable = true;
    // System permissions are requested once at the start, then an optional backup step.
    setState(() => _stage = _Stage.permission);
  }

  /// Once the backup is restored from the PIN creation screen.
  ///
  /// Recovery has brought all the data and the application PIN has been installed,
  /// so the "restore" step at the end of onboarding is no longer offered. Status
  /// permission to read again from the recovery results database: if the original device
  /// If you've asked for permission, that step is skipped too.
  Future<void> _afterRecoveredStart() async {
    _pinAvailable = true;
    _onboardingDone = true;

    final repo = await ref.read(settingsRepositoryProvider.future);
    // The contents of the backup do not contain device accounting, so onboarding markers
    // should be written here yourself. Without this, turning off the PIN will later
    // throws the user back to the PIN creation screen.
    await repo.setOnboardingDone(true);
    _permissionNotYetRequested = !await repo.permissionRequested();
    if (!mounted) return;
    setState(
      () => _stage = _permissionNotYetRequested
          ? _Stage.permission
          : _Stage.ready,
    );
  }

  /// Called after permission is requested or when a permission step is skipped.
  ///
  /// For new installations, the next stage is to restore data from the cloud.
  /// For installations where onboarding has been completed, go directly to the application.
  Future<void> _afterPermission() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setPermissionRequested(true);
    if (!mounted) return;
    setState(() => _stage = _onboardingDone ? _Stage.ready : _Stage.backup);
  }

  /// Called after a successful restore or during a backup step
  /// is skipped, so onboarding is never stuck here.
  Future<void> _afterBackup() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setOnboardingDone(true);
    _onboardingDone = true;
    if (mounted) setState(() => _stage = _Stage.ready);
  }

  @override
  Widget build(BuildContext context) {
    // Changing PIN or deleting data from Settings changes that stage
    // correct, so the entire check is repeated — not just the PIN status.
    ref.listen(updateSecurityProvider, (_, _) => _checkRepeat());

    return switch (_stage) {
      // The background is blank in the color of the theme: nothing that could be mistaken for a page, and
      // there's no flash of the lock screen before the true destination is known.
      _Stage.loading => const _StageLoading(),
      _Stage.error => _ScreenErrorDatabase(onStartRepeat: _startFromEmpty),
      _Stage.broken => _ScreenDataBroken(onStartRepeat: _deleteDataBroken),
      _Stage.locked => LockPage(onOpen: _afterOpen),
      _Stage.createPin => PinSetupPage(
        onDone: _afterPin,
        onRestore: () => setState(() => _stage = _Stage.restore),
      ),
      _Stage.restore => RestoreStartPage(
        onDone: _afterRecoveredStart,
        onCancel: () => setState(() => _stage = _Stage.createPin),
      ),
      _Stage.permission => PermissionPage(onDone: _afterPermission),
      _Stage.backup => TokenBackupPage(onDone: _afterBackup),
      _Stage.ready => const MainShell(),
    };
  }
}

/// Neutral background while PIN and onboarding status are still read.
///
/// Deliberately no spinner and no text: this only takes a few reads
/// milliseconds, and flashing elements are more distracting than blank backgrounds.
class _StageLoading extends StatelessWidget {
  const _StageLoading();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: const SizedBox.expand(),
    );
  }
}

/// Recovery screen when the local database cannot be opened.
///
/// The cause is always the same: the database file exists, but it is locked on Android
/// Keystore is no longer suitable (app data is restored from another device,
/// The keystore is reset, or the key is deleted without the file). Local data does not
/// can be saved, but the user must still have a way out — without
/// This screen of the application only displays a blank page.
class _ScreenErrorDatabase extends StatelessWidget {
  const _ScreenErrorDatabase({required this.onStartRepeat});

  final VoidCallback onStartRepeat;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_reset,
                  size: 48,
                  color: themeData.colorScheme.error,
                ),
                const SizedBox(height: Spacing.lg),
                Text(
                  'Data lokal tidak bisa dibuka',
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'Kunci database di perangkat ini sudah tidak cocok dengan '
                  'berkasnya, jadi catatan di perangkat tidak bisa dibaca lagi. '
                  'Mulai dari kosong akan menghapus berkas itu; cadangan di '
                  'cloud tetap bisa dipulihkan pada langkah berikutnya.',
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.xl),
                FilledButton(
                  onPressed: onStartRepeat,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetTouch),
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

/// The screen when the lock matches but the file contents are corrupted.
///
/// Corrupted files cannot be repaired from within the application, and saving them
/// only makes the application fail to open every time it is run. Because it's one-
/// the only way is to start from blank, then restore from backup.
/// What's important: users are informed that their data is **not lost** during
/// The backup exists, and the PIN remains valid because the Keystore key is not deleted.
class _ScreenDataBroken extends StatelessWidget {
  const _ScreenDataBroken({required this.onStartRepeat});

  final VoidCallback onStartRepeat;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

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
                  color: themeData.colorScheme.error,
                ),
                const SizedBox(height: Spacing.lg),
                Text(
                  'Berkas data rusak',
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'Catatan di perangkat ini tidak bisa dibaca lagi, biasanya '
                  'karena perangkat mati saat aplikasi sedang menyimpan. '
                  'PIN Anda tetap berlaku.',
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'Setelah dimulai dari kosong, buka Pengaturan → Cadangan dan '
                  'pulihkan dari backup terakhir.',
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.xl),
                FilledButton(
                  onPressed: onStartRepeat,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetTouch),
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
