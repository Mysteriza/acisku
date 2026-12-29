import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart' show SqliteException;

import '../db/app_database.dart';
import '../db/tables.dart';
import '../errors/failure.dart';
import '../settings/settings_repository.dart';
import 'backup_crypto.dart';
import 'backup_remote.dart';
import 'local_backup_storage.dart';

/// Backup format version. Increased when load order changes and version
/// old can no longer be restored as is.
///
/// Version 1: transaction, wallet, category, transfer, target, contribution.
/// Version 2: added `settings` (non-secret application preference).
/// Version 3: transactions may come from savings (`goal_id`), and
///          `wallet_id` may be empty.
/// Version 4: English database schema, enum values, meta keys, and JSON keys.
/// Backups from versions before 4 are deliberately not restored: the user
/// creates a new backup to replace the old one on the server.
const int versionSchemaBackup = 4;

/// Table key that determines the fingerprint of the backup contents. The order remains that way
/// fingerprints can always be compared.
const List<String> _fingerprintKeys = [
  'transactions',
  'wallets',
  'categories',
  'transfers',
  'savingGoals',
  'savingContributions',
  'settings',
];

/// Preferences that are backed up — only those that change the app's behavior.
///
/// Deliberately left out: backup tokens and API keys (both on Android
/// Keystore, never entered payload), as well as device accounting such as
/// `onboarding_done`, `permission_requested`, last backup time, and fingerprint
/// reserve. Restoring the book will make the new device count
/// onboarding is complete, even though the PIN has not been created.
///
/// `read_bank_active` and `debug_active` are stored in the database even on the Android side
/// read it from other storage; the value is copied back after
/// recovery so the user doesn't have to turn the switch on again.
const Set<String> keySettingsBackedUp = SettingsRepository.backedUpKeys;

/// What happens to one manual backup request.
enum StatusBackup {
  /// The database contents are different from the last backup, so they are sent to the server.
  sent,

  /// The contents of the database are exactly the same as the last backup; delivery skipped.
  notChanged,
}

/// Results of one manual backup.
class ResultsBackup {
  const ResultsBackup({
    required this.status,
    required this.amountTransaction,
    required this.time,
  });

  final StatusBackup status;
  final int amountTransaction;

  /// Applicable backup time in the cloud. `null` if you haven't already
  /// successfully sent backup.
  final DateTime? time;
}

/// A backup that has been opened and is ready to be applied.
///
/// Separating "open" from "overwrite" is the point: the user can see
/// what will come in (how many transactions, wallet, category, target) before
/// the data is replaced, and the downloaded content does not need to be retrieved —
/// reshoots may have different backups.
class PreviewRecovery {
  const PreviewRecovery({
    required this.backup,
    required this.content,
    required this.amountTransaction,
    required this.amountWallet,
    required this.amountCategory,
    required this.amountTarget,
    this.parameterPin,
  });

  final BackupInfo backup;

  /// The decrypted payload is ready to be applied.
  final Map<String, dynamic> content;

  final int amountTransaction;
  final int amountWallet;
  final int amountCategory;
  final int amountTarget;
  final ParameterPin? parameterPin;
}

/// The result of one recovery.
class ResultsRecovery {
  const ResultsRecovery({
    required this.amountTransaction,
    required this.backup,
    this.parameterPin,
  });

  final int amountTransaction;
  final BackupInfo backup;

  /// Salt PIN and Argon2id parameters of the newly recovered envelope.
  ///
  /// `null` if the backup is not encrypted or uses envelope version 1. If
  /// Yes, the caller can save the newly typed PIN using this value
  /// so that this device holds the same hash as the original device —
  /// recovery and subsequent backup so no need for a PIN anymore.
  final ParameterPin? parameterPin;
}

/// Acisku backup and restore via own server.
///
/// Backups are manual: run when the user requests it (pull Home
/// down or button in Settings). There is no automatic sending, and
/// delivery is skipped if the contents of the database have not changed since the last backup.
///
/// The payload contains the transaction (required) along with wallet, category, transfer, target
/// savings and contributions. Supporting tables are sent as a result of the transaction
/// designate wallets and categories via foreign keys: recover transactions without
/// the wallet will just fail on new devices.
class BackupService {
  BackupService(
    this._db,
    this._remote,
    this._settings, {
    LocalBackupStorage? localStorage,
  }) : _local = localStorage ?? MethodChannelLocalBackupStorage();

  final AppDatabase _db;
  final BackupRemote _remote;
  final SettingsRepository _settings;
  final LocalBackupStorage _local;

  /// Number of newest local backup files kept in the chosen folder.
  static const int localBackupRetention = 5;

  // ── Tokens ─────────────────────────── ────────────────────────────

  Future<bool> haveToken() => _remote.haveToken();

  /// A stored token, for the owner's own viewing or copying.
  ///
  /// Only used setup screen after PIN is confirmed; never
  /// used in the backup path or written to the log.
  Future<String?> tokenSaved() => _remote.tokenSaved();

  Future<void> deleteToken() => _remote.deleteToken();

  /// Ensures the token is received by the server without changing any data.
  Future<int> _ujiToken() async => (await _remote.list()).length;

  /// Stores tokens only when the server receives them.
  ///
  /// If rejected, the old token is restored again to the correct settings
  /// the road is not damaged by misplacement.
  Future<void> saveTokenVerified(String token) async {
    final previous = await _remote.tokenSaved();
    await _remote.saveToken(token);
    try {
      await _ujiToken();
    } on Object {
      if (previous == null || previous.isEmpty) {
        await _remote.deleteToken();
      } else {
        await _remote.saveToken(previous);
      }
      rethrow;
    }
  }

  // ── Reserve ────────────────────────── ──────────────────────────

  /// Time of the last successful backup sent to the cloud.
  Future<DateTime?> lastBackedUp() => _settings.backupLast();

  /// Final backup failure that will not recover without action
  /// user, or `null` if none exists.
  Future<({String message, DateTime time})?> failedPermanent() =>
      _settings.backupFailed();

  /// Compiles a backup payload from the current database contents.
  ///
  /// Six tables are read in **one** transaction. Read it before
  /// separately, so that writes that land between them produce
  /// incoherent backup — e.g. transaction that designates that wallet
  /// not saved. Such backups fail to be restored on the device
  /// others, and only discovered when the data is already needed.
  Future<Map<String, Object?>> payload() {
    return _db.transaction(() async {
      final wallet = await _db.select(_db.wallets).get();
      final category = await _db.select(_db.categories).get();
      final transaction = await _db.select(_db.transactions).get();
      final transfer = await _db.select(_db.transfers).get();
      final target = await _db.select(_db.savingGoals).get();
      final contribution = await _db.select(_db.savingContributions).get();

      return {
        'schemaVersion': versionSchemaBackup,
        'created_at': DateTime.now().toIso8601String(),
        'transactions': [for (final t in transaction) _transaction(t)],
        'wallets': [for (final d in wallet) _wallet(d)],
        'categories': [for (final k in category) _category(k)],
        'transfers': [for (final t in transfer) _transfer(t)],
        'savingGoals': [for (final t in target) _target(t)],
        'savingContributions': [for (final k in contribution) _contribution(k)],
        'settings': await _settingsNotSecret(),
      };
    });
  }

  /// Decent app preferences transfer to other devices.
  Future<Map<String, String>> _settingsNotSecret() async {
    final results = <String, String>{};
    for (final key in keySettingsBackedUp) {
      final value = await _db.readMeta(key);
      if (value != null) results[key] = value;
    }
    return results;
  }

  /// Send the backup now, or skip it if the contents have not changed.
  ///
  /// [key] required: backups are **always** sent in an encrypted envelope. In the past
  /// there's a "no key, send as is" path for calls that haven't
  /// have a PIN, and that path allows financial data to come out in a form
  /// read — breaking the project's own rules. Now the key is a condition.
  ///
  /// Throws [RemoteBackupFailure] if token has not been set, server rejected,
  /// or network failure; Local data is never touched in this path.
  Future<ResultsBackup> backup({required BackupKey key}) async {
    final content = await payload();
    final fingerprint = await _fingerprint(content);
    final amount = (content['transactions']! as List).length;
    final last = await _settings.backupLast();

    // No money records and no history: nothing worth backing up yet.
    if (_hasNoMoneyData(content) && last == null) {
      return const ResultsBackup(
        status: StatusBackup.notChanged,
        amountTransaction: 0,
        time: null,
      );
    }

    if (await _settings.fingerprintBackup() == fingerprint) {
      return ResultsBackup(
        status: StatusBackup.notChanged,
        amountTransaction: amount,
        time: last,
      );
    }

    try {
      await _remote.send(await wrapBackup(content, key));
    } on RemoteBackupFailure catch (e) {
      // Only failures that will not self-recover are recorded. Network
      // off will recover when the user switches signal, and save it only
      // creating warnings that appear and then disappear without meaning.
      if (e.permanent) await _settings.setBackupFailed(e.message);
      rethrow;
    }

    final now = DateTime.now();
    await _settings.setBackupLast(now);
    await _settings.setFingerprintBackup(fingerprint);
    // Success means the old token problem no longer applies.
    await _settings.deleteBackupFailed();

    return ResultsBackup(
      status: StatusBackup.sent,
      amountTransaction: amount,
      time: now,
    );
  }

  /// True when the database has no wallets, targets, or money movement rows.
  ///
  /// Seeded categories and preferences alone are not useful backup content;
  /// a wallet or target without transactions is real data and must be saved.
  bool _hasNoMoneyData(Map<String, Object?> content) {
    List<Object?> rows(String key) {
      final value = content[key];
      return value is List ? value : const [];
    }

    return rows('transactions').isEmpty &&
        rows('wallets').isEmpty &&
        rows('transfers').isEmpty &&
        rows('savingGoals').isEmpty &&
        rows('savingContributions').isEmpty;
  }

  /// Stable content fingerprint: only the table content, no content creation timestamp.
  Future<String> _fingerprint(Map<String, Object?> payload) async {
    final material = jsonEncode({
      for (final key in _fingerprintKeys) key: payload[key],
    });
    final hash = await Sha256().hash(utf8.encode(material));
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Latest backup on the server, or `null` if it doesn't exist yet.
  Future<BackupInfo?> backupLatest() async {
    final list = await _remote.list();
    return list.isEmpty ? null : list.first;
  }

  // ── Local backup ─────────────────────── ────────────────────────

  Future<String> destination() => _settings.backupDestination();

  Future<void> setDestination(String value) =>
      _settings.setBackupDestination(value);

  /// Persisted folder URI, or `null` when the user has not chosen one.
  Future<String?> localFolder() async {
    final uri = await _settings.localBackupFolder();
    return uri == null || uri.isEmpty ? null : uri;
  }

  Future<String?> localFolderName() async {
    final folder = await localFolder();
    if (folder == null) return null;
    return _local.folderName(folder);
  }

  /// Opens the system folder picker and saves the granted folder.
  Future<String?> pickLocalFolder() async {
    final uri = await _local.pickFolder();
    if (uri == null) return null;
    await _settings.setLocalBackupFolder(uri);
    return _local.folderName(uri);
  }

  Future<DateTime?> lastBackedUpLocal() => _settings.localBackupLast();

  /// Encrypts the current data and writes one new file inside the local folder.
  ///
  /// Works fully offline and never touches the cloud server or network token.
  Future<ResultsBackup> backupLocal({required BackupKey key}) async {
    final content = await payload();
    final fingerprint = await _fingerprint(content);
    final amount = (content['transactions']! as List).length;
    final last = await _settings.localBackupLast();

    if (_hasNoMoneyData(content) && last == null) {
      return const ResultsBackup(
        status: StatusBackup.notChanged,
        amountTransaction: 0,
        time: null,
      );
    }
    if (await _settings.fingerprintBackupLocal() == fingerprint) {
      return ResultsBackup(
        status: StatusBackup.notChanged,
        amountTransaction: amount,
        time: last,
      );
    }

    final folder = await localFolder();
    if (folder == null) {
      throw const LocalBackupFailure(
        'Folder cadangan lokal belum dipilih.',
        permanent: true,
      );
    }

    final now = DateTime.now();
    String two(int value, [int width = 2]) =>
        value.toString().padLeft(width, '0');
    final fileName =
        'acisku-backup-${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}-'
        '${two(now.millisecond, 3)}.json';
    final envelope = jsonEncode(await wrapBackup(content, key));

    try {
      await _local.write(
        folderUri: folder,
        fileName: fileName,
        content: envelope,
      );
      await _pruneLocal(folder);
    } on LocalBackupFailure catch (e) {
      if (e.permanent) await _settings.setBackupFailed(e.message);
      rethrow;
    }

    await _settings.setLocalBackupLast(now);
    await _settings.setFingerprintBackupLocal(fingerprint);
    await _settings.deleteBackupFailed();

    return ResultsBackup(
      status: StatusBackup.sent,
      amountTransaction: amount,
      time: now,
    );
  }

  Future<void> _pruneLocal(String folder) async {
    try {
      final files = [...await _local.list(folder)]
        ..sort((a, b) => b.name.compareTo(a.name));
      for (final old in files.skip(localBackupRetention)) {
        await _local.delete(old.id);
      }
    } on Object {
      // Cleanup failure must not invalidate a backup that was just written.
    }
  }

  /// Local backup files newest first.
  Future<List<BackupInfo>> localBackups() async {
    final folder = await localFolder();
    if (folder == null) return const [];
    final files = [...await _local.list(folder)]
      ..sort((a, b) => b.name.compareTo(a.name));
    return [
      for (final file in files)
        BackupInfo(id: file.id, time: file.modified, size: file.size),
    ];
  }

  Future<BackupInfo?> backupLatestLocal() async {
    final list = await localBackups();
    return list.isEmpty ? null : list.first;
  }

  Future<Map<String, dynamic>> _fetchLocal(String fileUri) async {
    final text = await _local.read(fileUri);
    try {
      final content = jsonDecode(text);
      if (content is Map<String, dynamic>) return content;
      if (content is Map) return content.cast<String, dynamic>();
    } on FormatException {
      // Fall through to the safe message below.
    }
    throw const LocalBackupFailure('Berkas cadangan lokal tidak dikenali.');
  }

  Future<bool> necessaryPinLocal(
    BackupInfo backup, {
    ({List<int> hash, List<int> salt})? material,
  }) async {
    final raw = await _fetchLocal(backup.id);
    _makesureEncrypted(raw);
    final pinSalt = pinSaltEnvelope(raw);
    if (material != null &&
        pinSalt != null &&
        _sameBytes(material.salt, pinSalt)) {
      return false;
    }
    return true;
  }

  Future<PreviewRecovery> openPreviewLocal(
    BackupInfo backup, {
    String? pin,
    ({List<int> hash, List<int> salt})? material,
  }) async {
    final raw = await _fetchLocal(backup.id);
    final content = await _openWhenEncrypted(raw, pin, material: material);
    int amount(String key) {
      final row = content[key];
      return row is List ? row.length : 0;
    }

    return PreviewRecovery(
      backup: backup,
      content: content,
      amountTransaction: amount('transactions'),
      amountWallet: amount('wallets'),
      amountCategory: amount('categories'),
      amountTarget: amount('savingGoals'),
      parameterPin: parameterPinEnvelope(raw),
    );
  }

  // ── Recovery ───────────────────────── ──────────────────────────

  /// Restores one specific backup.
  ///
  /// The UI is used after the user approves a backup that is due
  /// displayed, so that what is restored is exactly that backup — not the backup
  /// others that fall between confirmation and recovery.
  ///
  /// [material] is the hash of this device's PIN (if any): if the salt is the same
  /// with what is recorded on the envelope, recovery takes place without a PIN. Apart from that
  /// The [pin] used when the backup was created is required. Document without envelope
  /// rejected because there was no way to prove its authenticity.
  Future<ResultsRecovery> restoreBackup(
    BackupInfo backup, {
    String? pin,
    ({List<int> hash, List<int> salt})? material,
  }) async {
    final preview = await openPreview(backup, pin: pin, material: material);
    return applyPreview(preview);
  }

  /// Download and open a single backup without touching local data.
  ///
  /// Use the recovery screen to display the contents of the backup first.
  Future<PreviewRecovery> openPreview(
    BackupInfo backup, {
    String? pin,
    ({List<int> hash, List<int> salt})? material,
  }) async {
    final raw = await _remote.fetch(backup.id);
    final content = await _openWhenEncrypted(raw, pin, material: material);

    int amount(String key) {
      final row = content[key];
      return row is List ? row.length : 0;
    }

    return PreviewRecovery(
      backup: backup,
      content: content,
      amountTransaction: amount('transactions'),
      amountWallet: amount('wallets'),
      amountCategory: amount('categories'),
      amountTarget: amount('savingGoals'),
      parameterPin: parameterPinEnvelope(raw),
    );
  }

  /// Replaces the contents of the database with the preview that has been opened.
  ///
  /// [fromCloud] keeps the fingerprint of the source so the next backup skips
  /// unchanged data, while the other destination is marked stale and will
  /// upload its own copy next time.
  Future<ResultsRecovery> applyPreview(
    PreviewRecovery preview, {
    bool fromCloud = true,
  }) async {
    final amount = await restore(preview.content);
    final fingerprint = await _fingerprint(await payload());

    if (fromCloud) {
      await _settings.setFingerprintBackup(fingerprint);
      await _settings.clearFingerprintBackupLocal();
    } else {
      await _settings.setFingerprintBackupLocal(fingerprint);
      await _settings.clearFingerprintBackup();
    }

    return ResultsRecovery(
      amountTransaction: amount,
      backup: preview.backup,
      parameterPin: preview.parameterPin,
    );
  }

  /// `true` if this backup requires a PIN typed by the user.
  ///
  /// `false` if this device already holds the same PIN hash as that
  /// used when the backup is created — in that case the restore runs itself.
  Future<bool> necessaryPin(
    BackupInfo backup, {
    ({List<int> hash, List<int> salt})? material,
  }) async {
    final raw = await _remote.fetch(backup.id);
    _makesureEncrypted(raw);

    final pinSalt = pinSaltEnvelope(raw);
    if (material != null &&
        pinSalt != null &&
        _sameBytes(material.salt, pinSalt)) {
      return false;
    }
    return true;
  }

  /// Reject payloads that are not encrypted envelopes.
  ///
  /// The message states why, not just "failed": the owner needs to know that
  /// the file is not trustworthy, not that the application is corrupt.
  void _makesureEncrypted(Map<String, dynamic> raw) {
    if (backupEncrypted(raw) && raw['version'] == versionEnvelope) return;
    throw const RemoteBackupFailure(
      'Cadangan dari versi lama tidak didukung atau tidak terenkripsi. '
      'Buat cadangan baru dari aplikasi versi ini untuk menimpa cadangan lama.',
    );
  }

  /// Open the encrypted envelope.
  ///
  /// The sequence: key from device PIN hash (without asking) → PIN
  /// user typed → failed with clear message.
  ///
  /// Documents without envelopes are **rejected**. The `format` marker in the payload can
  /// written whoever answered the request to the server, so the presence or
  /// its absence should not determine whether it is believed or not. Accepting cargo without
  /// envelopes used to mean owners could get fake notebooks and settings
  /// weakened key without knowing the PIN.
  Future<Map<String, dynamic>> _openWhenEncrypted(
    Map<String, dynamic> raw,
    String? pin, {
    ({List<int> hash, List<int> salt})? material,
  }) async {
    _makesureEncrypted(raw);

    final pinSalt = pinSaltEnvelope(raw);
    if (material != null &&
        pinSalt != null &&
        _sameBytes(material.salt, pinSalt)) {
      // The backup salt is in the envelope, so the key is derived with that salt.
      final key = await BackupKey.fromHashPin(
        material.hash,
        salt: saltEnvelope(raw),
        pinSalt: material.salt,
      );
      final content = await openBackupWithKey(raw, key.key);
      if (content != null) return content;
      // Device keys do not match (e.g. PIN has been changed): go to PIN.
    }

    if (pin == null || pin.trim().isEmpty) {
      throw const RemoteBackupFailure(
        'Cadangan ini terkunci PIN. Masukkan PIN yang dipakai saat cadangan '
        'dibuat.',
      );
    }

    final content = await openBackup(raw, pin.trim());
    if (content == null) throw const PinBackupWrongFailure();
    return content;
  }

  bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Rejects unreasonable backup contents **before** local data is touched.
  ///
  /// The backup envelope is AES-GCM authenticated, so this is not a defense
  /// against intruders: what is guarded is a **damaged** backup — files from
  /// incorrect old version, or truncated payload. Without this check,
  /// zero/negative amount and foreign transaction types enter directly into the money table.
  ///
  /// For complete backup, each transaction must also designate a wallet and
  /// saved categories. Without it recovery fails in the middle with
  /// general message, even though the reasons can be stated.
  void _validateContent({
    required List<Map<String, dynamic>> transaction,
    required List<Map<String, dynamic>> wallet,
    required List<Map<String, dynamic>> category,
    required List<Map<String, dynamic>> transfer,
    required List<Map<String, dynamic>> target,
    required List<Map<String, dynamic>> contribution,
    required bool complete,
  }) {
    RemoteBackupFailure broken(String cause) => RemoteBackupFailure(
      'Isi cadangan tidak sah: $cause Data lokal tidak '
      'diubah.',
    );

    bool isValidAmount(Object? value, {bool okNol = false}) =>
        value is int && (okNol ? value >= 0 : value > 0);

    final idWallet = {
      for (final d in wallet)
        if (d['id'] is String) d['id'] as String,
    };
    final typeCategory = <String, String>{
      for (final k in category)
        if (k['id'] is String && k['type'] is String)
          k['id'] as String: k['type'] as String,
    };
    // Savings target that is saved, to check the source of funds in the form of
    // savings. Older version backups don't have `goal_id` at all.
    final idTarget = {
      for (final t in target)
        if (t['id'] is String) t['id'] as String,
    };

    for (final d in wallet) {
      if (d['id'] is! String || (d['id'] as String).isEmpty) {
        throw broken('dompet tanpa id.');
      }
      if (d['initial_balance'] is! int) {
        throw broken('saldo awal dompet bukan angka.');
      }
    }

    for (final k in category) {
      if (k['id'] is! String || (k['id'] as String).isEmpty) {
        throw broken('kategori tanpa id.');
      }
      final type = k['type'];
      if (type != TransactionType.income && type != TransactionType.expense) {
        throw broken('jenis kategori tidak dikenal.');
      }
    }

    for (final t in transaction) {
      if (t['id'] is! String || (t['id'] as String).isEmpty) {
        throw broken('transaksi tanpa id.');
      }
      if (!isValidAmount(t['amount'])) {
        throw broken('nominal transaksi harus lebih besar dari nol.');
      }
      final type = t['type'];
      if (type != TransactionType.income && type != TransactionType.expense) {
        throw broken('jenis transaksi tidak dikenal.');
      }
      if (complete) {
        final walletId = t['wallet_id'];
        final categoryId = t['category_id'];
        final goalId = t['goal_id'];

        // Exactly one source of funds: wallet or savings. Zero resources means money
        // emerge from nothing; two sources cut two places at once.
        final availableWallet = walletId is String;
        final availableSavings = goalId is String;
        if (availableWallet == availableSavings) {
          throw broken('transaksi harus punya tepat satu sumber dana.');
        }
        if (availableWallet && !idWallet.contains(walletId)) {
          throw broken('transaksi menunjuk dompet yang tidak ada.');
        }
        if (availableSavings && !idTarget.contains(goalId)) {
          throw broken('transaksi menunjuk tabungan yang tidak ada.');
        }
        if (type == TransactionType.income && !availableWallet) {
          // Income must go into the wallet; adding to savings funds is
          // deposit, and the row is in the contribution table.
          throw broken('pemasukan harus bersumber dari dompet.');
        }
        if (categoryId is! String || !typeCategory.containsKey(categoryId)) {
          throw broken('transaksi menunjuk kategori yang tidak ada.');
        }
        if (typeCategory[categoryId] != type) {
          throw broken('jenis kategori tidak cocok dengan jenis transaksi.');
        }
      }
    }

    for (final t in transfer) {
      if (!isValidAmount(t['amount'])) {
        throw broken('nominal transfer harus lebih besar dari nol.');
      }
      final from = t['from_wallet_id'];
      final to = t['to_wallet_id'];
      if (from is! String || to is! String) {
        throw broken('transfer tanpa dompet asal atau tujuan.');
      }
      if (from == to) {
        throw broken('transfer menuju dompet yang sama.');
      }
      if (complete && (!idWallet.contains(from) || !idWallet.contains(to))) {
        throw broken('transfer menunjuk dompet yang tidak ada.');
      }
    }

    for (final t in target) {
      if (t['id'] is! String || (t['id'] as String).isEmpty) {
        throw broken('target tabungan tanpa id.');
      }
      if (!isValidAmount(t['target_amount'])) {
        throw broken('target tabungan harus lebih besar dari nol.');
      }
    }

    final activeContribution = <String, int>{};
    for (final k in contribution) {
      if (k['id'] is! String || (k['id'] as String).isEmpty) {
        throw broken('catatan target tanpa id.');
      }
      final goalId = k['goal_id'];
      if (goalId is! String || (complete && !idTarget.contains(goalId))) {
        throw broken('catatan target menunjuk target yang tidak ada.');
      }
      final walletId = k['wallet_id'];
      if (walletId != null &&
          (walletId is! String || (complete && !idWallet.contains(walletId)))) {
        throw broken('catatan target menunjuk dompet yang tidak ada.');
      }
      final amount = k['amount'];
      if (amount is! int || amount == 0) {
        throw broken('nominal catatan target tidak boleh nol.');
      }
      if (k['deleted_at'] == null) {
        activeContribution[goalId] = (activeContribution[goalId] ?? 0) + amount;
      }
    }

    if (complete) {
      // Each active target balance must be non-negative after subtracting
      // expenses paid from savings. A negative balance is impossible data.
      final spentFromGoal = <String, int>{};
      for (final t in transaction) {
        final goalId = t['goal_id'];
        if (goalId is String &&
            t['deleted_at'] == null &&
            t['type'] == TransactionType.expense) {
          final amount = t['amount'];
          if (amount is int) {
            spentFromGoal[goalId] = (spentFromGoal[goalId] ?? 0) + amount;
          }
        }
      }
      for (final goalId in idTarget) {
        final balance =
            (activeContribution[goalId] ?? 0) - (spentFromGoal[goalId] ?? 0);
        if (balance < 0) {
          throw broken('saldo target tabungan tidak boleh minus.');
        }
      }
    }
  }

  /// Replaces database contents with backup contents in one transaction.
  ///
  /// Failing in the middle means nothing has changed. If the load only loads
  /// `transactions`, only that table is replaced and other data is left.
  Future<int> restore(Map<String, dynamic> data) async {
    final version = data['schemaVersion'];
    if (version is! num || version.toInt() < versionSchemaBackup) {
      throw const RemoteBackupFailure(
        'Cadangan dari versi lama tidak didukung. Buat cadangan baru '
        'dari aplikasi versi ini untuk menimpa cadangan lama.',
      );
    }
    if (version.toInt() > versionSchemaBackup) {
      throw const RemoteBackupFailure(
        'Cadangan dibuat aplikasi versi lebih baru. Perbarui Acisku dulu.',
      );
    }

    final rowTransaction = data['transactions'];
    if (rowTransaction is! List) {
      throw const RemoteBackupFailure('Isi cadangan tidak dikenali.');
    }

    final transaction = _list(rowTransaction);
    final complete = data.containsKey('wallets');
    final wallet = _list(data['wallets']);
    final category = _list(data['categories']);
    final transfer = _list(data['transfers']);
    final target = _list(data['savingGoals']);
    final contribution = _list(data['savingContributions']);
    final settings = _settingsFromBackup(data['settings']);

    // Checked before a single row is deleted. Corrupted backups are a no-no
    // bringing impossible money figures into the database; denial here
    // keeps local data intact and the message states why.
    _validateContent(
      transaction: transaction,
      wallet: wallet,
      category: category,
      transfer: transfer,
      target: target,
      contribution: contribution,
      complete: complete,
    );

    try {
      await _replaceContent(
        complete: complete,
        wallet: wallet,
        category: category,
        transaction: transaction,
        transfer: transfer,
        target: target,
        contribution: contribution,
        settings: settings,
      );
    } on TypeError {
      // The backup contents from the server do not match the expected form. The message
      // made clear because this is the only failure that comes from outside.
      throw const RemoteBackupFailure(
        'Isi cadangan tidak sesuai format. Data lokal tidak diubah.',
      );
    } on SqliteException {
      // Database guard rejected its contents: foreign key not found, `CHECK`
      // violated, or duplicate id. The SQLite message mentions the table name and value
      // parameters, so they should not be passed to the screen — replaced by a sentence
      // who mentions the consequences. The transaction has been cancelled, so the data is local
      // intact.
      throw const RemoteBackupFailure(
        'Isi cadangan tidak cocok dengan data di perangkat ini. '
        'Data lokal tidak diubah.',
      );
    }

    return transaction.length;
  }

  /// Exchange the contents of an entire table in one database transaction.
  Future<void> _replaceContent({
    required bool complete,
    required List<Map<String, dynamic>> wallet,
    required List<Map<String, dynamic>> category,
    required List<Map<String, dynamic>> transaction,
    required List<Map<String, dynamic>> transfer,
    required List<Map<String, dynamic>> target,
    required List<Map<String, dynamic>> contribution,
    required Map<String, String> settings,
  }) {
    return _db.transaction(() async {
      // The delete order follows the foreign key: child first, parent last.
      if (complete) {
        await _db.delete(_db.savingContributions).go();
      }
      await _db.delete(_db.transactions).go();
      if (complete) {
        await _db.delete(_db.transfers).go();
        await _db.delete(_db.savingGoals).go();
        await _db.delete(_db.categories).go();
        await _db.delete(_db.wallets).go();
      }

      for (final d in wallet) {
        await _db
            .into(_db.wallets)
            .insert(
              WalletsCompanion.insert(
                id: d['id'] as String,
                name: d['name'] as String,
                type: Value(d['type'] as String),
                initialBalance: Value(d['initial_balance'] as int),
                icon: Value(d['icon'] as String),
                color: Value(d['color'] as int),
                sortOrder: Value(d['sort_order'] as int),
                archived: Value(d['archived'] == true),
                createdAt: d['created_at'] as int,
                updatedAt: d['updated_at'] as int,
                deletedAt: Value(d['deleted_at'] as int?),
              ),
            );
      }

      for (final k in category) {
        await _db
            .into(_db.categories)
            .insert(
              CategoriesCompanion.insert(
                id: k['id'] as String,
                name: k['name'] as String,
                type: k['type'] as String,
                icon: k['icon'] as String,
                color: k['color'] as int,
                sortOrder: Value(k['sort_order'] as int),
                defaultValue: Value(k['default_value'] == true),
                createdAt: k['created_at'] as int,
                updatedAt: k['updated_at'] as int,
                deletedAt: Value(k['deleted_at'] as int?),
              ),
            );
      }

      // The savings target is inserted **before** the transaction: from the time of expenditure
      // may be sourced from savings, column `goal_id` refers to this table and
      // the foreign key will fail if the order is reversed. In the past, targets were written down
      // last because no one pointed it out.
      for (final g in target) {
        await _db
            .into(_db.savingGoals)
            .insert(
              SavingGoalsCompanion.insert(
                id: g['id'] as String,
                name: g['name'] as String,
                targetAmount: g['target_amount'] as int,
                deadline: Value(g['deadline'] as int?),
                icon: Value(g['icon'] as String),
                color: Value(g['color'] as int),
                achievedAt: Value(g['achieved_at'] as int?),
                createdAt: g['created_at'] as int,
                updatedAt: g['updated_at'] as int,
                deletedAt: Value(g['deleted_at'] as int?),
              ),
            );
      }

      for (final t in transaction) {
        await _db
            .into(_db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: t['id'] as String,
                type: t['type'] as String,
                amount: t['amount'] as int,
                walletId: Value(t['wallet_id'] as String?),
                goalId: Value(t['goal_id'] as String?),
                categoryId: t['category_id'] as String,
                note: Value(t['note'] as String?),
                occurredAt: t['occurred_at'] as int,
                source: Value(t['source'] as String),
                createdAt: t['created_at'] as int,
                updatedAt: t['updated_at'] as int,
                deletedAt: Value(t['deleted_at'] as int?),
              ),
            );
      }

      for (final t in transfer) {
        await _db
            .into(_db.transfers)
            .insert(
              TransfersCompanion.insert(
                id: t['id'] as String,
                fromWalletId: t['from_wallet_id'] as String,
                toWalletId: t['to_wallet_id'] as String,
                amount: t['amount'] as int,
                note: Value(t['note'] as String?),
                occurredAt: t['occurred_at'] as int,
                createdAt: t['created_at'] as int,
                updatedAt: t['updated_at'] as int,
                deletedAt: Value(t['deleted_at'] as int?),
              ),
            );
      }

      for (final k in contribution) {
        await _db
            .into(_db.savingContributions)
            .insert(
              SavingContributionsCompanion.insert(
                id: k['id'] as String,
                goalId: k['goal_id'] as String,
                walletId: Value(k['wallet_id'] as String?),
                amount: k['amount'] as int,
                note: Value(k['note'] as String?),
                occurredAt: k['occurred_at'] as int,
                createdAt: k['created_at'] as int,
                updatedAt: k['updated_at'] as int,
                deletedAt: Value(k['deleted_at'] as int?),
              ),
            );
      }

      // Preferences are also written in the same transaction so that data and
      // the settings never separate: failure in the middle means nothing
      // that changes, including the settings.
      for (final entry in settings.entries) {
        await _db.writeMeta(entry.key, entry.value);
      }
    });
  }

  /// Reading the backup `settings` section, only the key should be restored.
  Map<String, String> _settingsFromBackup(Object? value) {
    if (value is! Map) return const {};
    final results = <String, String>{};
    for (final entry in value.entries) {
      final key = entry.key;
      final content = entry.value;
      if (key is! String || !keySettingsBackedUp.contains(key)) {
        continue;
      }
      if (content is String) results[key] = content;
    }
    return results;
  }

  List<Map<String, dynamic>> _list(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  Map<String, dynamic> _wallet(Wallet d) => {
    'id': d.id,
    'name': d.name,
    'type': d.type,
    'initial_balance': d.initialBalance,
    'icon': d.icon,
    'color': d.color,
    'sort_order': d.sortOrder,
    'archived': d.archived,
    'created_at': d.createdAt,
    'updated_at': d.updatedAt,
    'deleted_at': d.deletedAt,
  };

  Map<String, dynamic> _category(Category k) => {
    'id': k.id,
    'name': k.name,
    'type': k.type,
    'icon': k.icon,
    'color': k.color,
    'sort_order': k.sortOrder,
    'default_value': k.defaultValue,
    'created_at': k.createdAt,
    'updated_at': k.updatedAt,
    'deleted_at': k.deletedAt,
  };

  Map<String, dynamic> _transaction(Transaction t) => {
    'id': t.id,
    'type': t.type,
    'amount': t.amount,
    'wallet_id': t.walletId,
    'goal_id': t.goalId,
    'category_id': t.categoryId,
    'note': t.note,
    'occurred_at': t.occurredAt,
    'source': t.source,
    'created_at': t.createdAt,
    'updated_at': t.updatedAt,
    'deleted_at': t.deletedAt,
  };

  Map<String, dynamic> _transfer(Transfer t) => {
    'id': t.id,
    'from_wallet_id': t.fromWalletId,
    'to_wallet_id': t.toWalletId,
    'amount': t.amount,
    'note': t.note,
    'occurred_at': t.occurredAt,
    'created_at': t.createdAt,
    'updated_at': t.updatedAt,
    'deleted_at': t.deletedAt,
  };

  Map<String, dynamic> _target(SavingsGoal t) => {
    'id': t.id,
    'name': t.name,
    'target_amount': t.targetAmount,
    'deadline': t.deadline,
    'icon': t.icon,
    'color': t.color,
    'achieved_at': t.achievedAt,
    'created_at': t.createdAt,
    'updated_at': t.updatedAt,
    'deleted_at': t.deletedAt,
  };

  Map<String, dynamic> _contribution(SavingsContribution k) => {
    'id': k.id,
    'goal_id': k.goalId,
    'wallet_id': k.walletId,
    'amount': k.amount,
    'note': k.note,
    'occurred_at': k.occurredAt,
    'created_at': k.createdAt,
    'updated_at': k.updatedAt,
    'deleted_at': k.deletedAt,
  };
}
