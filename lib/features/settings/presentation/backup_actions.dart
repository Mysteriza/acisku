import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/auto_backup.dart';
import '../../../core/backup/backup_crypto.dart';
import '../../../core/backup/backup_remote.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/crypto/key_manager.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/widgets/pin_dialog.dart';

/// Retrieve a backup key for this session.
///
/// The order:
/// 1. session key that has been prepared when the application is opened;
/// 2. **hash PIN stored in Android Keystore** → HKDF, without asking
///    anything (this is the normal route, including when logging in using fingerprint);
/// 3. only if the device does not use a PIN at all: request the PIN once.
///
/// So backing up never asks for a PIN as long as the app PIN is active.
Future<BackupKey?> fetchKeyBackup(
  BuildContext context,
  WidgetRef ref, {
  String reason =
      'Perangkat ini tidak memakai PIN. Masukkan PIN untuk mengunci cadangan. '
      'PIN tidak ikut terkirim ke server.',
}) async {
  final saved = ref.read(backupKeyProvider);
  if (saved != null) return saved;

  final fromHash = await ref
      .read(backupAutomaticallyProvider)
      .keyWithoutDialog();
  if (fromHash != null) return fromHash;

  if (!context.mounted) return null;
  final pin = await requestPin(
    context,
    title: 'PIN untuk mengenkripsi',
    message: reason,
    label: 'PIN cadangan',
  );
  if (pin == null) return null;

  // Without a saved PIN, a new salt PIN is created and written onto the envelope.
  // so that other devices can still open it with the same PIN.
  final key = await BackupKey.fromPin(pin, pinSalt: randomByte(16));
  ref.read(backupKeyProvider.notifier).save(key);
  return key;
}

/// Restore a backup, requesting a PIN only when necessary.
///
/// Recovery on devices with the same PIN runs on its own; new device
/// Still asked for the PIN used when the backup was made.
///
/// Both the Reserve page and the onboarding steps are used, so that the rules are the same
/// in both places.
Future<ResultsRecovery> restoreWithPin(
  BuildContext context,
  WidgetRef ref, {
  required BackupService service,
  required BackupInfo backup,
}) async {
  final preview = await previewWithPin(
    context,
    ref,
    service: service,
    backup: backup,
  );
  return service.applyPreview(preview);
}

/// Download and open a single backup without replacing local data.
///
/// Separated from recovery so users can see the contents first.
/// A PIN is requested here because opening the envelope does require a PIN — after stage
/// The contents are already in memory, so there's no need to ask for confirmation again.
Future<PreviewRecovery> previewWithPin(
  BuildContext context,
  WidgetRef ref, {
  required BackupService service,
  required BackupInfo backup,
}) async {
  final material = await ref.read(pinHasherProvider).backupMaterial();

  String? pin;
  if (await service.necessaryPin(backup, material: material)) {
    if (!context.mounted) {
      throw const RemoteBackupFailure('Pemulihan dibatalkan.');
    }
    pin = await requestPin(
      context,
      title: 'PIN cadangan',
      message: 'Masukkan PIN yang dipakai saat cadangan dibuat.',
      label: 'PIN saat backup',
    );
    if (pin == null) {
      throw const RemoteBackupFailure('Pemulihan dibatalkan.');
    }
  }

  try {
    final preview = await service.openPreview(
      backup,
      pin: pin,
      material: material,
    );
    LogDebug.instance.info(
      'Pratinjau pemulihan: ${preview.amountTransaction} transaksi, '
      'PIN ${pin == null ? 'dari perangkat' : 'diketik'}.',
    );
    return preview;
  } on Object catch (e, trace) {
    LogDebug.instance.error('Pratinjau pemulihan gagal', e, trace);
    rethrow;
  }
}

/// Manual backup to the cloud, instantly without confirmation dialog.
///
/// Pulling Home down is already a user intent, so the "want
/// backups?" just add one tap. If the contents of the database have not changed since
/// last backup, delivery skipped and the message mentions that.
///
/// Returns the result when the sending is running; `null` if failed.
Future<ResultsBackup?> backupManualToCloud(
  BuildContext context,
  WidgetRef ref,
) async {
  final messenger = ScaffoldMessenger.of(context);
  void message(String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  final key = await fetchKeyBackup(context, ref);
  if (key == null) {
    message('Backup dibatalkan: PIN tidak diisi.');
    return null;
  }

  try {
    final service = await ref.read(backupServiceProvider.future);
    final results = await service.backup(key: key);

    LogDebug.instance.info(
      'Backup: ${results.status.name}, ${results.amountTransaction} transaksi.',
    );
    message(switch (results.status) {
      StatusBackup.sent => 'Backup berhasil!',
      StatusBackup.notChanged => 'Tidak ada yang perlu dicadangkan.',
    });
    return results;
  } on AciskuFailure catch (e) {
    LogDebug.instance.error('Backup gagal', e.message);
    message(e.message);
    return null;
  } on Object catch (e, trace) {
    LogDebug.instance.error('Backup gagal', e, trace);
    message('Backup gagal. Coba lagi nanti.');
    return null;
  }
}
