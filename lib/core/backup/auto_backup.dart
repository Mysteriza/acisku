import 'dart:async';

import 'package:drift/drift.dart' show TableUpdate, TableUpdateQuery;
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../debug/app_log.dart';
import '../errors/failure.dart';
import '../providers.dart';
import '../security/backup_key.dart';
import 'backup_crypto.dart';
import 'backup_service.dart';

/// Automatic backup to the cloud.
///
/// It is triggered by actual data changes instead of only app lifecycle:
/// 1. every database change (business tables and backed-up preferences) is
///    debounced briefly and uploaded while the app is in use;
/// 2. app resumed checks for pending changes and resets retry backoff;
/// 3. app paused/detached and the exit button flush immediately;
/// 4. connectivity restored retries pending uploads immediately;
/// 5. failed uploads retry with exponential backoff while the app is alive.
///
/// The content fingerprint in [BackupService] makes every trigger idempotent:
/// if nothing changed since the last successful upload, no network request is
/// made. Pending work survives process death because the next opening compares
/// the current payload with the stored fingerprint.
///
/// Auto backup cannot encrypt without a device PIN: the backup key is derived
/// from the PIN hash in Android Keystore. Missing PIN/token is therefore stored
/// as a visible blocked state rather than silently skipped.
class BackupAutomatically {
  BackupAutomatically(
    this._ref, {
    this.changeDebounce = const Duration(seconds: 3),
    this.retryBase = const Duration(seconds: 15),
    this.retryMax = const Duration(minutes: 15),
    this.periodicCheck = const Duration(minutes: 15),
  });

  final Ref _ref;

  /// Changes are coalesced for this long before uploading.
  final Duration changeDebounce;

  /// First retry delay after a network/server failure.
  final Duration retryBase;

  /// Maximum retry delay after repeated failures.
  final Duration retryMax;

  /// Safety-net check while the app stays open.
  final Duration periodicCheck;

  StreamSubscription<Set<TableUpdate>>? _dataSub;
  AppDatabase? _watchedDb;
  VoidCallback? _onlineListener;
  Timer? _debounceTimer;
  Timer? _retryTimer;
  Timer? _periodicTimer;
  Future<bool>? _inFlight;

  bool _started = false;
  bool _running = false;
  bool _dirty = true;
  bool _changedDuringRun = false;
  int _failures = 0;

  /// Attach database/connectivity listeners and run an initial check.
  ///
  /// Safe to call more than once; [stop] detaches everything.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _dirty = true;
    _changedDuringRun = false;
    _failures = 0;

    final db = await _ref.read(appDatabaseProvider.future);
    if (!_started) return;
    _attachDatabase(db);

    try {
      final connection = _ref.read(connectionProvider);
      void listener() => _onOnlineChanged();
      _onlineListener = listener;
      connection.online.addListener(listener);
      _periodicTimer = Timer.periodic(periodicCheck, (_) {
        if (!_started || _inFlight != null) return;
        if (_dirty) unawaited(run());
      });
    } on Object {
      // Connectivity is an optimization; database changes still trigger backup.
    }

    await run();
  }

  /// Detach all listeners and timers; an in-flight upload is left to finish.
  void stop() {
    if (!_started) return;
    _started = false;
    _dataSub?.cancel();
    _dataSub = null;
    _watchedDb = null;
    final listener = _onlineListener;
    _onlineListener = null;
    if (listener != null) {
      try {
        _ref.read(connectionProvider).online.removeListener(listener);
      } on Object {
        // Provider may already be disposed during app teardown.
      }
    }
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _periodicTimer?.cancel();
    _periodicTimer = null;
  }

  /// Watch business tables on [db], replacing a previous database if the
  /// provider recreated it (for example after clearing all local data).
  void _attachDatabase(AppDatabase db) {
    if (identical(_watchedDb, db)) return;
    _watchedDb = db;
    _dataSub?.cancel();
    _dataSub = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            db.wallets,
            db.categories,
            db.transactions,
            db.transfers,
            db.savingGoals,
            db.savingContributions,
          ]),
        )
        .listen((_) => _onDatabaseChanged());
  }

  /// Backup key from device PIN hash, without dialogue.
  ///
  /// `null` means the device does not use a PIN and no manual-backup session
  /// key is active, so automatic backup must be reported as blocked.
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

  /// Report a backed-up preference change (app_meta is not watched directly
  /// because backup bookkeeping itself writes into app_meta).
  void notifyDataChanged() {
    _onDatabaseChanged();
  }

  void _onDatabaseChanged() {
    if (!_started) return;
    _dirty = true;
    if (_running) {
      _changedDuringRun = true;
      return;
    }
    _schedule(changeDebounce);
  }

  void _onOnlineChanged() {
    if (!_started) return;
    if (!_ref.read(connectionProvider).online.value) return;
    _retryTimer?.cancel();
    _retryTimer = null;
    _failures = 0;
    if (_dirty) unawaited(run());
  }

  void _schedule(Duration delay) {
    if (!_started) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      _debounceTimer = null;
      unawaited(run());
    });
  }

  Duration _retryDelay() {
    var delay = retryBase;
    for (var i = 1; i < _failures; i++) {
      if (delay >= retryMax) return retryMax;
      delay *= 2;
    }
    return delay > retryMax ? retryMax : delay;
  }

  void _armRetry() {
    if (!_started) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(_retryDelay(), () {
      _retryTimer = null;
      unawaited(run());
    });
  }

  /// App returned to the foreground: check pending work and clear backoff.
  Future<bool> resume() async {
    if (!_started) return false;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _failures = 0;
    _dirty = true;
    return run();
  }

  /// App is leaving the foreground or exiting: flush immediately.
  Future<bool> flush() async {
    if (!_started) return run();
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    final current = _inFlight;
    if (current != null) await current;
    return run();
  }

  /// Send backup if something needs to be sent.
  ///
  /// Returns `true` only when data is actually uploaded.
  Future<bool> run() async {
    final current = _inFlight;
    if (current != null) return current;
    final future = _run();
    _inFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) _inFlight = null;
    }
  }

  Future<bool> _run() async {
    _changedDuringRun = false;
    _running = true;
    try {
      if (_started) {
        final db = await _ref.read(appDatabaseProvider.future);
        if (_started) _attachDatabase(db);
      }
      final service = await _ref.read(backupServiceProvider.future);
      final local = await service.destination() == 'local';

      if (local) {
        if (await service.localFolder() == null) {
          final hasHistory = await service.lastBackedUpLocal() != null;
          await _setBlocked(
            hasHistory ? 'folder cadangan lokal belum dipilih' : null,
          );
          _dirty = false;
          AppLog.instance.info(
            AppLogArea.backup,
            'auto_backup_skipped',
            fields: {'reason': 'local_folder_missing'},
          );
          return false;
        }
      } else if (!await service.haveToken()) {
        final hasHistory = await service.lastBackedUp() != null;
        await _setBlocked(hasHistory ? 'token cadangan belum diatur' : null);
        _dirty = false;
        AppLog.instance.info(
          AppLogArea.backup,
          'auto_backup_skipped',
          fields: {'reason': 'token_missing'},
        );
        return false;
      }

      final key = await keyWithoutDialog();
      if (key == null) {
        await _setBlocked('PIN belum aktif');
        _dirty = false;
        AppLog.instance.info(
          AppLogArea.backup,
          'auto_backup_skipped',
          fields: {'reason': 'pin_inactive'},
        );
        return false;
      }

      await _setBlocked(null);
      if (!local && _started) {
        try {
          if (!_ref.read(connectionProvider).online.value) {
            _dirty = true;
            AppLog.instance.info(
              AppLogArea.backup,
              'auto_backup_waiting_offline',
            );
            return false;
          }
        } on Object {
          // Connection state unavailable: try the upload anyway.
        }
      }
      final results = local
          ? await service.backupLocal(key: key)
          : await service.backup(key: key);
      _failures = 0;
      _retryTimer?.cancel();
      _retryTimer = null;
      _dirty = false;
      AppLog.instance.info(
        AppLogArea.backup,
        'auto_backup_finished',
        fields: {
          'destination': local ? 'local' : 'cloud',
          'status': results.status.name,
          'count': results.amountTransaction,
        },
      );
      return results.status == StatusBackup.sent;
    } on RemoteBackupFailure catch (e, trace) {
      return _handleFailure(permanent: e.permanent, error: e, trace: trace);
    } on LocalBackupFailure catch (e, trace) {
      return _handleFailure(permanent: e.permanent, error: e, trace: trace);
    } on Object catch (e, trace) {
      return _handleFailure(permanent: false, error: e, trace: trace);
    } finally {
      _running = false;
      if (_changedDuringRun) {
        _changedDuringRun = false;
        final retryActive = _retryTimer?.isActive ?? false;
        if (_started && !retryActive) {
          _dirty = true;
          _schedule(changeDebounce);
        }
      }
    }
  }

  Future<bool> _handleFailure({
    required bool permanent,
    required Object error,
    required StackTrace trace,
  }) async {
    AppLog.instance.error(
      AppLogArea.backup,
      'auto_backup_failed',
      error: error,
      trace: trace,
      fields: {'permanent': permanent},
    );
    if (permanent) {
      // Token rejected, folder revoked, or PIN key unavailable: retrying
      // cannot fix it. The next open/resume or a settings change triggers
      // another attempt.
      _failures = 0;
      _dirty = false;
      _retryTimer?.cancel();
      _retryTimer = null;
      return false;
    }
    _failures++;
    _dirty = true;
    _armRetry();
    return false;
  }

  Future<void> _setBlocked(String? reason) async {
    final repo = await _ref.read(settingsRepositoryProvider.future);
    final current = await repo.backupBlocked();
    if (current == reason) return;
    if (reason == null) {
      await repo.deleteBackupBlocked();
    } else {
      await repo.setBackupBlocked(reason);
    }
  }
}

final backupAutomaticallyProvider = Provider<BackupAutomatically>((ref) {
  final backup = BackupAutomatically(ref);
  ref.onDispose(backup.stop);
  return backup;
});
