import 'dart:convert';

import '../db/app_database.dart';
import 'reminder.dart';

/// `app_meta` keys. All the values ​​here are not secret.
abstract final class MetaKey {
  static const tema = 'tema';
  static const biometricActive = 'biometrik_aktif';
  static const autoLockSecond = 'auto_lock_detik';
  static const onboardingDone = 'onboarding_selesai';

  /// Notification and microphone permissions have already been requested (may be denied).
  static const permissionRequested = 'izin_diminta';
  static const reminderActive = 'pengingat_aktif';
  static const reminderHour = 'pengingat_jam';
  static const reminderMinute = 'pengingat_menit';
  static const reminderMessage = 'pengingat_pesan';
  static const reminderList = 'pengingat_daftar_v1';
  static const summaryNightActive = 'ringkasan_malam_aktif';
  static const summaryNightHour = 'ringkasan_malam_jam';
  static const summaryNightMinute = 'ringkasan_malam_menit';
  static const backupLast = 'backup_terakhir';
  static const fingerprintBackup = 'backup_sidik_v1';

  /// Backup failure that will not recover itself, as JSON
  /// (`pesan`, `waktu`).
  ///
  /// Only permanent failures are recorded: network failure is the usual state
  /// and no need to chase users. Revoked tokens, on the other hand, create
  /// every subsequent backup failed as well — and that used to happen without one
  /// also notification.
  static const backupFailed = 'backup_gagal_v1';

  /// List of AI sources (provider, name, model, sequence) as JSON.
  ///
  /// **Deliberately didn't back up**: the key is in the Android Keystore, so
  /// restoring this list on another device only results in that source
  /// can't be used.
  static const sourceAi = 'sumber_ai_v1';
  static const balanceHidden = 'saldo_tersembunyi';

  /// Are the savings target funds added to the Total Balance?
  static const includeTargetsInTotal = 'sertakan_target_di_total';

  /// The Assistant privacy banner has already been closed once by the user.
  static const privacyAssistant = 'privasi_asisten_v1';

  /// "Read bank notifications" switch.
  ///
  /// The value is also written to the widget's own storage because of the Android side
  /// (`BankNotificationService`) read it without Flutter. **Database is
  /// source of truth**: the value is also backed up, then copied to the side
  /// Android while the application is running and after recovery.
  static const readBankActive = 'baca_bank_aktif';

  /// "Debugging mode" switch. Just like [readActiveBank], the value is copied
  /// to a bookmark file that is read before the database is opened.
  static const debugActive = 'debug_aktif';
}

/// Application preferences stored in local database.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<String?> _read(String kunci) => _db.readMeta(kunci);

  Future<void> _write(String kunci, String nilai) =>
      _db.writeMeta(kunci, nilai);

  Future<bool> _readBool(String kunci, {bool bawaan = false}) async {
    final nilai = await _read(kunci);
    if (nilai == null) return bawaan;
    return nilai == '1';
  }

  /// Same as [_readBool], but differentiates "unsaved" from "dead".
  Future<bool?> _readBoolOrNull(String kunci) async {
    final nilai = await _read(kunci);
    if (nilai == null) return null;
    return nilai == '1';
  }

  Future<void> _writeBool(String kunci, bool nilai) =>
      _write(kunci, nilai ? '1' : '0');

  Future<int> _readInt(String kunci, {int bawaan = 0}) async {
    final nilai = await _read(kunci);
    return int.tryParse(nilai ?? '') ?? bawaan;
  }

  // Theme
  Future<String> tema() async => await _read(MetaKey.tema) ?? 'sistem';
  Future<void> setTema(String nilai) => _write(MetaKey.tema, nilai);

  // Biometrics
  Future<bool> biometricActive() =>
      _readBool(MetaKey.biometricActive, bawaan: false);
  Future<void> setBiometricActive(bool nilai) =>
      _writeBool(MetaKey.biometricActive, nilai);

  // Auto-lock in seconds. 0 means immediately.
  Future<int> autoLockSecond() async =>
      await _readInt(MetaKey.autoLockSecond, bawaan: 0);
  Future<void> setAutoLockSecond(int nilai) =>
      _write(MetaKey.autoLockSecond, '$nilai');

  // Onboarding
  Future<bool> onboardingDone() =>
      _readBool(MetaKey.onboardingDone, bawaan: false);
  Future<void> setOnboardingDone(bool nilai) =>
      _writeBool(MetaKey.onboardingDone, nilai);

  Future<bool> permissionRequested() =>
      _readBool(MetaKey.permissionRequested, bawaan: false);
  Future<void> setPermissionRequested(bool nilai) =>
      _writeBool(MetaKey.permissionRequested, nilai);

  // Daily reminder
  Future<bool> reminderActive() =>
      _readBool(MetaKey.reminderActive, bawaan: false);
  Future<void> setReminderActive(bool nilai) =>
      _writeBool(MetaKey.reminderActive, nilai);

  Future<({int hour, int minute})> reminderTime() async => (
    hour: await _readInt(MetaKey.reminderHour, bawaan: 20),
    minute: await _readInt(MetaKey.reminderMinute, bawaan: 0),
  );

  Future<void> setReminderTime(int hour, int minute) async {
    await _write(MetaKey.reminderHour, '$hour');
    await _write(MetaKey.reminderMinute, '$minute');
  }

  Future<bool> privacyAssistantRead() =>
      _readBool(MetaKey.privacyAssistant, bawaan: false);

  Future<void> setPrivacyAssistantRead(bool nilai) =>
      _writeBool(MetaKey.privacyAssistant, nilai);

  // Daily balance summary. Separate from the reminder list because of its content
  // calculated from data, not user-written fixed messages.
  Future<bool> summaryNightActive() =>
      _readBool(MetaKey.summaryNightActive, bawaan: false);

  Future<void> setSummaryNightActive(bool nilai) =>
      _writeBool(MetaKey.summaryNightActive, nilai);

  Future<({int hour, int minute})> summaryNightTime() async => (
    hour: await _readInt(MetaKey.summaryNightHour, bawaan: 21),
    minute: await _readInt(MetaKey.summaryNightMinute, bawaan: 0),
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
      final lama = Reminder(
        id: 'lama',
        hour: time.hour,
        minute: time.minute,
        message: await reminderMessage(),
      );
      await setReminderList([lama]);
      return [lama];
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
    final nilai = await _readInt(MetaKey.backupLast);
    if (nilai <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  Future<void> setBackupLast(DateTime time) =>
      _write(MetaKey.backupLast, '${time.millisecondsSinceEpoch}');

  /// The contents of the last successfully sent backup.
  ///
  /// Used to skip sending when the contents of the database have not changed since
  /// final backup.
  Future<String?> fingerprintBackup() => _read(MetaKey.fingerprintBackup);
  Future<void> setFingerprintBackup(String nilai) =>
      _write(MetaKey.fingerprintBackup, nilai);

  /// Last backup failure that will not recover itself, or `null`.
  Future<({String message, DateTime time})?> backupFailed() async {
    final raw = await _read(MetaKey.backupFailed);
    if (raw == null || raw.isEmpty) return null;
    try {
      final isi = jsonDecode(raw);
      if (isi is! Map) return null;
      final message = isi['pesan'];
      final cap = isi['waktu'];
      if (message is! String || cap is! int) return null;
      return (message: message, time: DateTime.fromMillisecondsSinceEpoch(cap));
    } on FormatException {
      return null;
    }
  }

  Future<void> setBackupFailed(String message) => _write(
    MetaKey.backupFailed,
    jsonEncode({
      'pesan': message,
      'waktu': DateTime.now().millisecondsSinceEpoch,
    }),
  );

  Future<void> deleteBackupFailed() => _write(MetaKey.backupFailed, '');

  // AI Source
  Future<String?> sourceAi() => _read(MetaKey.sourceAi);
  Future<void> setSourceAi(String json) => _write(MetaKey.sourceAi, json);

  // Persistent session preferences are saved as they are useful between openings
  Future<bool> balanceHidden() =>
      _readBool(MetaKey.balanceHidden, bawaan: false);
  Future<void> setBalanceHidden(bool nilai) =>
      _writeBool(MetaKey.balanceHidden, nilai);

  // Total calculation: savings target is calculated like a wallet by default.
  Future<bool> includeTargetsInTotal() =>
      _readBool(MetaKey.includeTargetsInTotal, bawaan: true);
  Future<void> setIncludeTargetsInTotal(bool nilai) =>
      _writeBool(MetaKey.includeTargetsInTotal, nilai);

  // A feature switch that is also read Android side
  Future<bool> readBankActive() =>
      _readBool(MetaKey.readBankActive, bawaan: false);

  /// Saved value, or `null` if it has not been saved.
  Future<bool?> readBankSaved() => _readBoolOrNull(MetaKey.readBankActive);

  Future<void> setReadBankActive(bool nilai) =>
      _writeBool(MetaKey.readBankActive, nilai);

  Future<bool> debugActive() => _readBool(MetaKey.debugActive, bawaan: false);

  Future<bool?> debugSaved() => _readBoolOrNull(MetaKey.debugActive);

  Future<void> setDebugActive(bool nilai) =>
      _writeBool(MetaKey.debugActive, nilai);
}
