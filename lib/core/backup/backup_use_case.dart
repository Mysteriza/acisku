import '../debug/app_log.dart';
import 'backup_crypto.dart';
import 'backup_remote.dart';
import 'backup_service.dart';

/// Application use-case for backup operations.
///
/// Chooses cloud or local destination, writes structured logs, exposes preview
/// and restore operations, and keeps that business logic out of widgets.
class BackupUseCase {
  BackupUseCase(this._service);

  final BackupService _service;

  Future<String> destination() => _service.destination();
  Future<void> setDestination(String value) => _service.setDestination(value);

  Future<bool> haveToken() => _service.haveToken();
  Future<String?> tokenSaved() => _service.tokenSaved();
  Future<void> saveTokenVerified(String token) =>
      _service.saveTokenVerified(token);
  Future<void> deleteToken() => _service.deleteToken();
  Future<({String message, DateTime time})?> failedPermanent() =>
      _service.failedPermanent();

  Future<String?> localFolder() => _service.localFolder();
  Future<String?> localFolderName() => _service.localFolderName();
  Future<String?> pickLocalFolder() => _service.pickLocalFolder();

  Future<DateTime?> lastBackedUp({required bool local}) =>
      local ? _service.lastBackedUpLocal() : _service.lastBackedUp();

  Future<ResultsBackup> backupNow({required BackupKey key}) async {
    try {
      final local = await _service.destination() == 'local';
      final results = local
          ? await _service.backupLocal(key: key)
          : await _service.backup(key: key);
      AppLog.instance.info(
        AppLogArea.backup,
        'backup_finished',
        fields: {
          'destination': local ? 'local' : 'cloud',
          'status': results.status.name,
          'count': results.amountTransaction,
        },
      );
      return results;
    } on Object catch (e, trace) {
      AppLog.instance.error(
        AppLogArea.backup,
        'backup_failed',
        error: e,
        trace: trace,
      );
      rethrow;
    }
  }

  Future<BackupInfo?> latestBackup({required bool local}) =>
      local ? _service.backupLatestLocal() : _service.backupLatest();

  Future<bool> necessaryPin(
    BackupInfo backup, {
    required bool local,
    ({List<int> hash, List<int> salt})? material,
  }) => local
      ? _service.necessaryPinLocal(backup, material: material)
      : _service.necessaryPin(backup, material: material);

  Future<PreviewRecovery> openPreview(
    BackupInfo backup, {
    required bool local,
    String? pin,
    ({List<int> hash, List<int> salt})? material,
  }) async {
    try {
      final preview = local
          ? await _service.openPreviewLocal(
              backup,
              pin: pin,
              material: material,
            )
          : await _service.openPreview(backup, pin: pin, material: material);
      AppLog.instance.info(
        AppLogArea.backup,
        'recovery_previewed',
        fields: {
          'count': preview.amountTransaction,
          'source': pin == null ? 'device' : 'typed',
        },
      );
      return preview;
    } on Object catch (e, trace) {
      AppLog.instance.error(
        AppLogArea.backup,
        'recovery_preview_failed',
        error: e,
        trace: trace,
      );
      rethrow;
    }
  }

  Future<ResultsRecovery> applyPreview(
    PreviewRecovery preview, {
    required bool local,
  }) => _service.applyPreview(preview, fromCloud: !local);

  /// Restores a cloud backup with a PIN typed by the user on onboarding.
  Future<ResultsRecovery> restoreWithTypedPin(
    BackupInfo backup, {
    required String pin,
  }) => _service.restoreBackup(backup, pin: pin);

  Future<Map<String, Object?>> snapshot() => _service.payload();

  Future<void> restoreSnapshot(Map<String, Object?> before) =>
      _service.restore(before);
}
