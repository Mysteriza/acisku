import 'dart:convert';

import '../db/app_database.dart';
import 'reminder.dart';

/// `app_meta` keys. All the values ​​here are not secret.
abstract final class MetaKey {
  static const theme = 'theme';
  static const biometricActive = 'biometric_active';
  static const autoLockSecond = 'auto_lock_seconds';
  static const onboardingDone = 'onboarding_done';

  /// Notification permission has already been requested (may be denied).
  static const permissionRequested = 'permission_requested';
  static const reminderActive = 'reminder_active';
  static const reminderHour = 'reminder_hour';
  static const reminderMinute = 'reminder_minute';
  static const reminderMessage = 'reminder_message';
  static const reminderList = 'reminder_list_v1';
  static const summaryNightActive = 'nightly_summary_active';
  static const summaryNightHour = 'nightly_summary_hour';
  static const summaryNightMinute = 'nightly_summary_minute';
  static const backupLast = 'backup_last';
  static const fingerprintBackup = 'backup_fingerprint_v1';

  /// Backup destination: `cloud` (default) or `local`.
  static const backupDestination = 'backup_destination';

  /// Device-local folder URI and bookkeeping for local backups.
  ///
  /// Deliberately excluded from backup: a folder permission belongs to this
  /// device and would be invalid on another device.
  static const localBackupFolder = 'local_backup_folder_v1';
  static const localBackupLast = 'local_backup_last';
  static const fingerprintBackupLocal = 'local_backup_fingerprint_v1';

  /// Backup failure that will not recover itself, as JSON
  /// (`message`, `time`).
  ///
  /// Only permanent failures are recorded: network failure is the usual state
  /// and no need to chase users. Revoked tokens, on the other hand, create
  /// every subsequent backup failed as well — and that used to happen without one
  /// also notification.
  static const backupFailed = 'backup_failed_v1';

  /// Why automatic backup is currently inactive, or empty when active.
  static const autoBackupBlocked = 'backup_blocked_v1';

  /// List of AI sources (provider, name, model, sequence) as JSON.
  ///
  /// **Deliberately didn't back up**: the key is in the Android Keystore, so
  /// restoring this list on another device only results in that source
  /// can't be used.
  static const sourceAi = 'ai_sources_v1';
  static const balanceHidden = 'balance_hidden';

  /// Are the savings target funds added to the Total Balance?
  static const includeTargetsInTotal = 'include_targets_in_total';

  /// The Assistant privacy banner has already been closed once by the user.
  static const privacyAssistant = 'assistant_privacy_v1';

  /// "Read bank notifications" switch.
  ///
  /// The value is also written to the widget's own storage because of the Android side
  /// (`BankNotificationService`) read it without Flutter. **Database is
  /// source of truth**: the value is also backed up, then copied to the side
  /// Android while the application is running and after recovery.
  static const readBankActive = 'read_bank_active';

  /// "Debugging mode" switch. Just like [readActiveBank], the value is copied
  /// to a bookmark file that is read before the database is opened.
  static const debugActive = 'debug_active';
}

/// Application preferences stored in local database.
class SettingsRepository {
  SettingsRepository(this._db, {this.onBackupRelevantChange});

  final AppDatabase _db;

  /// Called after a preference that is included in cloud backup changes.
  final void Function()? onBackupRelevantChange;

  /// `app_meta` keys included in backup payloads.
  static const Set<String> backedUpKeys = {
    MetaKey.theme,
    MetaKey.autoLockSecond,
    MetaKey.biometricActive,
    MetaKey.balanceHidden,
    MetaKey.reminderList,
    MetaKey.summaryNightActive,
    MetaKey.summaryNightHour,
    MetaKey.summaryNightMinute,
    MetaKey.readBankActive,
    MetaKey.debugActive,
  };

  Future<String?> _read(String key) => _db.readMeta(key);

  Future<void> _write(String key, String value) async {
    await _db.writeMeta(key, value);
    if (backedUpKeys.contains(key)) onBackupRelevantChange?.call();
  }

  Future<bool> _readBool(String key, {bool defaultValue = false}) async {
    final value = await _read(key);
    if (value == null) return defaultValue;
    return value == '1';
  }

  /// Same as [_readBool], but differentiates "unsaved" from "dead".
  Future<bool?> _readBoolOrNull(String key) async {
    final value = await _read(key);
    if (value == null) return null;
    return value == '1';
  }

  Future<void> _writeBool(String key, bool value) =>
      _write(key, value ? '1' : '0');

  Future<int> _readInt(String key, {int defaultValue = 0}) async {
    final value = await _read(key);
    return int.tryParse(value ?? '') ?? defaultValue;
  }

  // Theme
  Future<String> theme() async => await _read(MetaKey.theme) ?? 'system';
  Future<void> setTheme(String value) => _write(MetaKey.theme, value);

  // Biometrics
  Future<bool> biometricActive() =>
      _readBool(MetaKey.biometricActive, defaultValue: false);
  Future<void> setBiometricActive(bool value) =>
      _writeBool(MetaKey.biometricActive, value);

  // Auto-lock in seconds. 0 means immediately.
  Future<int> autoLockSecond() async =>
      await _readInt(MetaKey.autoLockSecond, defaultValue: 0);
  Future<void> setAutoLockSecond(int value) =>
      _write(MetaKey.autoLockSecond, '$value');

  // Onboarding
  Future<bool> onboardingDone() =>
      _readBool(MetaKey.onboardingDone, defaultValue: false);
  Future<void> setOnboardingDone(bool value) =>
      _writeBool(MetaKey.onboardingDone, value);

  Future<bool> permissionRequested() =>
      _readBool(MetaKey.permissionRequested, defaultValue: false);
  Future<void> setPermissionRequested(bool value) =>
      _writeBool(MetaKey.permissionRequested, value);

  // Daily reminder
  Future<bool> reminderActive() =>
      _readBool(MetaKey.reminderActive, defaultValue: false);
  Future<void> setReminderActive(bool value) =>
      _writeBool(MetaKey.reminderActive, value);

  Future<({int hour, int minute})> reminderTime() async => (
    hour: await _readInt(MetaKey.reminderHour, defaultValue: 20),
    minute: await _readInt(MetaKey.reminderMinute, defaultValue: 0),
  );

  Future<void> setReminderTime(int hour, int minute) async {
    await _write(MetaKey.reminderHour, '$hour');
    await _write(MetaKey.reminderMinute, '$minute');
  }

  Future<bool> privacyAssistantRead() =>
      _readBool(MetaKey.privacyAssistant, defaultValue: false);

  Future<void> setPrivacyAssistantRead(bool value) =>
      _writeBool(MetaKey.privacyAssistant, value);

  // Daily balance summary. Separate from the reminder list because of its content
  // calculated from data, not user-written fixed messages.
  Future<bool> summaryNightActive() =>
      _readBool(MetaKey.summaryNightActive, defaultValue: false);

  Future<void> setSummaryNightActive(bool value) =>
      _writeBool(MetaKey.summaryNightActive, value);

  Future<({int hour, int minute})> summaryNightTime() async => (
    hour: await _readInt(MetaKey.summaryNightHour, defaultValue: 21),
    minute: await _readInt(MetaKey.summaryNightMinute, defaultValue: 0),
  );

  Future<void> setSummaryNightTime(int hour, int minute) async {
    await _write(MetaKey.summaryNightHour, '$hour');
    await _write(MetaKey.summaryNightMinute, '$minute');
  }

  Future<String> reminderMessage() async =>
      await _read(MetaKey.reminderMessage) ??
      'Sudah catat pengeluaran hari ini?';

  Future<void> setReminderMessage(String message) =>
      _write(MetaKey.reminderMessage, message);

  /// List of daily reminders, sorted by hour.
  ///
  /// Older single reminders are automatically migrated to a single entry,
  /// so existing schedules are not lost when the application is updated.
  Future<List<Reminder>> reminderList() async {
    final raw = await _read(MetaKey.reminderList);
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        if (data is List) {
          final results = <Reminder>[];
          for (final item in data) {
            final p = Reminder.from(item);
            if (p != null) results.add(p);
          }
          results.sort((a, b) => a.minuteDayThis.compareTo(b.minuteDayThis));
          return results;
        }
      } on FormatException {
        // Broken values: start from an empty list, do not fail the page.
      }
    }

    if (await reminderActive()) {
      final time = await reminderTime();
      final previous = Reminder(
        id: 'lama',
        hour: time.hour,
        minute: time.minute,
        message: await reminderMessage(),
      );
      await setReminderList([previous]);
      return [previous];
    }

    return const [];
  }

  Future<void> setReminderList(List<Reminder> list) {
    final sort = [...list]
      ..sort((a, b) => a.minuteDayThis.compareTo(b.minuteDayThis));
    return _write(
      MetaKey.reminderList,
      jsonEncode([for (final p in sort) p.toJson()]),
    );
  }

  // Reserve
  Future<DateTime?> backupLast() async {
    final value = await _readInt(MetaKey.backupLast);
    if (value <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(value);
  }

  Future<void> setBackupLast(DateTime time) =>
      _write(MetaKey.backupLast, '${time.millisecondsSinceEpoch}');

  /// The contents of the last successfully sent backup.
  ///
  /// Used to skip sending when the contents of the database have not changed since
  /// final backup.
  Future<String?> fingerprintBackup() => _read(MetaKey.fingerprintBackup);
  Future<void> setFingerprintBackup(String value) =>
      _write(MetaKey.fingerprintBackup, value);

  /// Last backup failure that will not recover itself, or `null`.
  Future<({String message, DateTime time})?> backupFailed() async {
    final raw = await _read(MetaKey.backupFailed);
    if (raw == null || raw.isEmpty) return null;
    try {
      final content = jsonDecode(raw);
      if (content is! Map) return null;
      final message = content['message'];
      final time = content['time'];
      if (message is! String || time is! int) return null;
      return (
        message: message,
        time: DateTime.fromMillisecondsSinceEpoch(time),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> setBackupFailed(String message) => _write(
    MetaKey.backupFailed,
    jsonEncode({
      'message': message,
      'time': DateTime.now().millisecondsSinceEpoch,
    }),
  );

  Future<void> deleteBackupFailed() => _write(MetaKey.backupFailed, '');

  /// Reason automatic backup cannot run (e.g. PIN inactive or token missing).
  Future<String?> backupBlocked() async {
    final raw = await _read(MetaKey.autoBackupBlocked);
    if (raw == null || raw.trim().isEmpty) return null;
    return raw;
  }

  Future<void> setBackupBlocked(String reason) =>
      _write(MetaKey.autoBackupBlocked, reason);

  Future<void> deleteBackupBlocked() => _write(MetaKey.autoBackupBlocked, '');

  // Local backup destination
  Future<String> backupDestination() async =>
      await _read(MetaKey.backupDestination) ?? 'cloud';

  Future<void> setBackupDestination(String value) =>
      _write(MetaKey.backupDestination, value);

  Future<String?> localBackupFolder() => _read(MetaKey.localBackupFolder);

  Future<void> setLocalBackupFolder(String uri) =>
      _write(MetaKey.localBackupFolder, uri);

  Future<void> deleteLocalBackupFolder() =>
      _write(MetaKey.localBackupFolder, '');

  Future<DateTime?> localBackupLast() async {
    final value = await _readInt(MetaKey.localBackupLast);
    if (value <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(value);
  }

  Future<void> setLocalBackupLast(DateTime time) =>
      _write(MetaKey.localBackupLast, '${time.millisecondsSinceEpoch}');

  Future<String?> fingerprintBackupLocal() =>
      _read(MetaKey.fingerprintBackupLocal);

  Future<void> setFingerprintBackupLocal(String value) =>
      _write(MetaKey.fingerprintBackupLocal, value);

  Future<void> clearFingerprintBackup() =>
      _write(MetaKey.fingerprintBackup, '');

  Future<void> clearFingerprintBackupLocal() =>
      _write(MetaKey.fingerprintBackupLocal, '');

  // AI Source
  Future<String?> sourceAi() => _read(MetaKey.sourceAi);
  Future<void> setSourceAi(String json) => _write(MetaKey.sourceAi, json);

  // Persistent session preferences are saved as they are useful between openings
  Future<bool> balanceHidden() =>
      _readBool(MetaKey.balanceHidden, defaultValue: false);
  Future<void> setBalanceHidden(bool value) =>
      _writeBool(MetaKey.balanceHidden, value);

  // Total calculation: savings target is calculated like a wallet by default.
  Future<bool> includeTargetsInTotal() =>
      _readBool(MetaKey.includeTargetsInTotal, defaultValue: true);
  Future<void> setIncludeTargetsInTotal(bool value) =>
      _writeBool(MetaKey.includeTargetsInTotal, value);

  // A feature switch that is also read Android side
  Future<bool> readBankActive() =>
      _readBool(MetaKey.readBankActive, defaultValue: false);

  /// Saved value, or `null` if it has not been saved.
  Future<bool?> readBankSaved() => _readBoolOrNull(MetaKey.readBankActive);

  Future<void> setReadBankActive(bool value) =>
      _writeBool(MetaKey.readBankActive, value);

  Future<bool> debugActive() =>
      _readBool(MetaKey.debugActive, defaultValue: false);

  Future<bool?> debugSaved() => _readBoolOrNull(MetaKey.debugActive);

  Future<void> setDebugActive(bool value) =>
      _writeBool(MetaKey.debugActive, value);
}
