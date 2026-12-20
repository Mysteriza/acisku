import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../debug/log_debug.dart';
import '../providers.dart';
import '../security/backup_key.dart';
import 'backup_crypto.dart';
import 'backup_service.dart';

/// Automatic backup to the cloud.
///
/// Two occasions, both without dialogue:
/// 1. once each app is opened (after lock screen is bypassed),
/// 2. when the application is closed — via the Exit button or when the application is closed
///    left to the background.
///
/// Circumstances that make backup impossible (token not yet
/// set, content has not changed, PIN is not active, network is off) is treated
/// as usual: skipped without message, logged to `debug.log`. Local data
/// never touched this route.
class BackupAutomatically {
  BackupAutomatically(this._ref);

  final Ref _ref;

  /// Marker "tried on opening this application".
  ///
  /// Stored in the provider instance, not in the widget: auto-lock is possible
  /// dump and reshape the application framework, and retry only
  /// useful if the user actually opens the application again.
  bool _alreadyOpened = false;

  /// Backup key from device PIN hash, without dialogue.
  ///
  /// `null` means the device does not use a PIN, so it can only be locked
  /// obtained by asking for a PIN — a no-no on the trail
  /// automatically.
  Future<BackupKey?> keyWithoutDialog() async {
    final saved = _ref.read(backupKeyProvider);
    if (saved != null) return saved;

    final material = await _ref.read(pinHasherProvider).backupMaterial();
    if (material == null) return null;

    final key = await BackupKey.fromHashPin(
      material.hash,
      pinSalt: material.salt,
    );
    _ref.read(backupKeyProvider.notifier).save(key);
    return key;
  }

  /// Runs a backup once per app open.
  Future<void> runOnce() async {
    if (_alreadyOpened) return;
    _alreadyOpened = true;
    await run();
  }

  /// Send backup if something needs to be sent.
  ///
  /// Returns `true` only when data is actually sent.
  Future<bool> run() async {
    try {
      final service = await _ref.read(backupServiceProvider.future);
      if (!await service.haveToken()) {
        LogDebug.instance.info('Backup otomatis dilewati: token belum diatur.');
        return false;
      }

      final key = await keyWithoutDialog();
      if (key == null) {
        LogDebug.instance.info('Backup otomatis dilewati: PIN belum aktif.');
        return false;
      }

      final results = await service.backup(key: key);
      LogDebug.instance.info(
        'Backup otomatis: ${results.status.name}, ${results.amountTransaction} '
        'transaksi.',
      );
      return results.status == StatusBackup.sent;
    } on Object catch (e, trace) {
      // Network down or server refusing is not a reason to bother users;
      // the next opportunity comes when the app is opened or closed again.
      LogDebug.instance.error('Backup otomatis gagal', e, trace);
      return false;
    }
  }
}

final backupAutomaticallyProvider = Provider<BackupAutomatically>(
  (ref) => BackupAutomatically(ref),
);
