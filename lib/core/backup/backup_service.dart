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

/// Backup format version. Increased when load order changes and version
/// old can no longer be restored as is.
///
/// Version 1: transaction, wallet, category, transfer, target, contribution.
/// Version 2: added `settings` (non-secret application preference).
/// Version 3: transactions may come from savings (`goal_id`), and
///          `wallet_id` may be empty.
/// Backups of older versions can still be restored: missing parts are skipped.
const int versionSchemaBackup = 3;

/// Table key that determines the fingerprint of the backup contents. The order remains that way
/// fingerprints can always be compared.
const List<String> _keyIsi = [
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
/// `onboarding_selesai`, `izin_diminta`, last backup time, and fingerprint
/// reserve. Restoring the book will make the new device count
/// onboarding is complete, even though the PIN has not been created.
///
/// `baca_bank_aktif` and `debug_aktif` are stored in the database even on the Android side
/// read it from other storage; the value is copied back after
/// recovery so the user doesn't have to turn the switch on again.
const Set<String> keySettingsBackedUp = {
  MetaKey.tema,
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
    required this.isi,
    required this.amountTransaction,
    required this.amountWallet,
    required this.amountCategory,
    required this.amountTarget,
    this.parameterPin,
  });

  final BackupInfo backup;

  /// The decrypted payload is ready to be applied.
  final Map<String, dynamic> isi;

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
  BackupService(this._db, this._remote, this._settings);

  final AppDatabase _db;
  final BackupRemote _remote;
  final SettingsRepository _settings;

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
    final lama = await _remote.tokenSaved();
    await _remote.saveToken(token);
    try {
      await _ujiToken();
    } on Object {
      if (lama == null || lama.isEmpty) {
        await _remote.deleteToken();
      } else {
        await _remote.saveToken(lama);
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
        'dibuat_pada': DateTime.now().toIso8601String(),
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
    for (final kunci in keySettingsBackedUp) {
      final nilai = await _db.readMeta(kunci);
      if (nilai != null) results[kunci] = nilai;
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
  Future<ResultsBackup> backup({required BackupKey kunci}) async {
    final isi = await payload();
    final fingerprint = await _fingerprint(isi);
    final amount = (isi['transactions']! as List).length;
    final last = await _settings.backupLast();

    // The database is empty and there has never been a backup: nothing whatsoever
    // worth sending, so don't create an empty backup on the server.
    if (amount == 0 && last == null) {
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
      await _remote.send(await wrapBackup(isi, kunci));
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

  /// Stable content fingerprint: only the table content, no content creation timestamp.
  Future<String> _fingerprint(Map<String, Object?> payload) async {
    final bahan = jsonEncode({
      for (final kunci in _keyIsi) kunci: payload[kunci],
    });
    final hash = await Sha256().hash(utf8.encode(bahan));
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Latest backup on the server, or `null` if it doesn't exist yet.
  Future<BackupInfo?> backupLatest() async {
    final list = await _remote.list();
    return list.isEmpty ? null : list.first;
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
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    final preview = await openPreview(backup, pin: pin, bahan: bahan);
    return applyPreview(preview);
  }

  /// Download and open a single backup without touching local data.
  ///
  /// Use the recovery screen to display the contents of the backup first.
  Future<PreviewRecovery> openPreview(
    BackupInfo backup, {
    String? pin,
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    final raw = await _remote.fetch(backup.id);
    final isi = await _openWhenEncrypted(raw, pin, bahan: bahan);

    int amount(String kunci) {
      final row = isi[kunci];
      return row is List ? row.length : 0;
    }

    return PreviewRecovery(
      backup: backup,
      isi: isi,
      amountTransaction: amount('transactions'),
      amountWallet: amount('wallets'),
      amountCategory: amount('categories'),
      amountTarget: amount('savingGoals'),
      parameterPin: parameterPinEnvelope(raw),
    );
  }

  /// Replaces the contents of the database with the preview that has been opened.
  Future<ResultsRecovery> applyPreview(PreviewRecovery preview) async {
    final amount = await restore(preview.isi);

    // The local data is now the same as the backup on the server, so it's local
    // equalized: pull Home after recovery does not resend that data
    // same. The last backup time was intentionally not changed.
    await _settings.setFingerprintBackup(await _fingerprint(await payload()));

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
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    final raw = await _remote.fetch(backup.id);
    _makesureEncrypted(raw);

    final pinSalt = pinSaltEnvelope(raw);
    if (bahan != null && pinSalt != null && _sama(bahan.salt, pinSalt)) {
      return false;
    }
    return true;
  }

  /// Reject payloads that are not encrypted envelopes.
  ///
  /// The message states why, not just "failed": the owner needs to know that
  /// the file is not trustworthy, not that the application is corrupt.
  void _makesureEncrypted(Map<String, dynamic> raw) {
    if (backupEncrypted(raw)) return;
    throw const RemoteBackupFailure(
      'Cadangan ini tidak terenkripsi, jadi tidak bisa dipercaya dan tidak '
      'dipulihkan. Buat cadangan baru dari aplikasi versi ini.',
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
    ({List<int> hash, List<int> salt})? bahan,
  }) async {
    _makesureEncrypted(raw);

    final pinSalt = pinSaltEnvelope(raw);
    if (bahan != null && pinSalt != null && _sama(bahan.salt, pinSalt)) {
      // The backup salt is in the envelope, so the key is derived with that salt.
      final kunci = await BackupKey.fromHashPin(
        bahan.hash,
        salt: saltEnvelope(raw),
        pinSalt: bahan.salt,
      );
      final isi = await openBackupWithKey(raw, kunci.kunci);
      if (isi != null) return isi;
      // Device keys do not match (e.g. PIN has been changed): go to PIN.
    }

    if (pin == null || pin.trim().isEmpty) {
      throw const RemoteBackupFailure(
        'Cadangan ini terkunci PIN. Masukkan PIN yang dipakai saat cadangan '
        'dibuat.',
      );
    }

    final isi = await openBackup(raw, pin.trim());
    if (isi == null) throw const PinBackupWrongFailure();
    return isi;
  }

  bool _sama(List<int> a, List<int> b) {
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
  /// zero/negative nominal and foreign transaction types enter directly into the money table.
  ///
  /// For complete backup, each transaction must also designate a wallet and
  /// saved categories. Without it recovery fails in the middle with
  /// general message, even though the reasons can be stated.
  void _validationIsi({
    required List<Map<String, dynamic>> transaction,
    required List<Map<String, dynamic>> wallet,
    required List<Map<String, dynamic>> category,
    required List<Map<String, dynamic>> transfer,
    required List<Map<String, dynamic>> target,
    required bool complete,
  }) {
    RemoteBackupFailure broken(String cause) => RemoteBackupFailure(
      'Isi cadangan tidak sah: $cause Data lokal tidak '
      'diubah.',
    );

    bool sahNominal(Object? nilai, {bool okNol = false}) =>
        nilai is int && (okNol ? nilai >= 0 : nilai > 0);

    final idWallet = {
      for (final d in wallet)
        if (d['id'] is String) d['id'] as String,
    };
    final typeCategory = <String, String>{
      for (final k in category)
        if (k['id'] is String && k['tipe'] is String)
          k['id'] as String: k['tipe'] as String,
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
      if (d['saldo_awal'] is! int) {
        throw broken('saldo awal dompet bukan angka.');
      }
    }

    for (final k in category) {
      if (k['id'] is! String || (k['id'] as String).isEmpty) {
        throw broken('kategori tanpa id.');
      }
      final tipe = k['tipe'];
      if (tipe != TransactionType.income && tipe != TransactionType.expense) {
        throw broken('jenis kategori tidak dikenal.');
      }
    }

    for (final t in transaction) {
      if (t['id'] is! String || (t['id'] as String).isEmpty) {
        throw broken('transaksi tanpa id.');
      }
      if (!sahNominal(t['nominal'])) {
        throw broken('nominal transaksi harus lebih besar dari nol.');
      }
      final tipe = t['tipe'];
      if (tipe != TransactionType.income && tipe != TransactionType.expense) {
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
        if (tipe == TransactionType.income && !availableWallet) {
          // Income must go into the wallet; adding to savings funds is
          // deposit, and the row is in the contribution table.
          throw broken('pemasukan harus bersumber dari dompet.');
        }
        if (categoryId is! String || !typeCategory.containsKey(categoryId)) {
          throw broken('transaksi menunjuk kategori yang tidak ada.');
        }
        if (typeCategory[categoryId] != tipe) {
          throw broken('jenis kategori tidak cocok dengan jenis transaksi.');
        }
      }
    }

    for (final t in transfer) {
      if (!sahNominal(t['nominal'])) {
        throw broken('nominal transfer harus lebih besar dari nol.');
      }
      final from = t['dari_wallet_id'];
      final to = t['ke_wallet_id'];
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
      if (!sahNominal(t['target_nominal'])) {
        throw broken('target tabungan harus lebih besar dari nol.');
      }
    }
  }

  /// Replaces database contents with backup contents in one transaction.
  ///
  /// Failing in the middle means nothing has changed. If the load only loads
  /// `transactions`, only that table is replaced and other data is left.
  Future<int> restore(Map<String, dynamic> data) async {
    final version = data['schemaVersion'];
    if (version is num && version.toInt() > versionSchemaBackup) {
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
    _validationIsi(
      transaction: transaction,
      wallet: wallet,
      category: category,
      transfer: transfer,
      target: target,
      complete: complete,
    );

    try {
      await _replaceIsi(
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
  Future<void> _replaceIsi({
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
                nama: d['nama'] as String,
                tipe: Value(d['tipe'] as String),
                saldoAwal: Value(d['saldo_awal'] as int),
                ikon: Value(d['ikon'] as String),
                warna: Value(d['warna'] as int),
                urutan: Value(d['urutan'] as int),
                diarsipkan: Value(d['diarsipkan'] == true),
                dibuatPada: d['dibuat_pada'] as int,
                diubahPada: d['diubah_pada'] as int,
                dihapusPada: Value(d['dihapus_pada'] as int?),
              ),
            );
      }

      for (final k in category) {
        await _db
            .into(_db.categories)
            .insert(
              CategoriesCompanion.insert(
                id: k['id'] as String,
                nama: k['nama'] as String,
                tipe: k['tipe'] as String,
                ikon: k['ikon'] as String,
                warna: k['warna'] as int,
                urutan: Value(k['urutan'] as int),
                bawaan: Value(k['bawaan'] == true),
                dibuatPada: k['dibuat_pada'] as int,
                diubahPada: k['diubah_pada'] as int,
                dihapusPada: Value(k['dihapus_pada'] as int?),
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
                nama: g['nama'] as String,
                targetNominal: g['target_nominal'] as int,
                tenggat: Value(g['tenggat'] as int?),
                ikon: Value(g['ikon'] as String),
                warna: Value(g['warna'] as int),
                tercapaiPada: Value(g['tercapai_pada'] as int?),
                dibuatPada: g['dibuat_pada'] as int,
                diubahPada: g['diubah_pada'] as int,
                dihapusPada: Value(g['dihapus_pada'] as int?),
              ),
            );
      }

      for (final t in transaction) {
        await _db
            .into(_db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: t['id'] as String,
                tipe: t['tipe'] as String,
                nominal: t['nominal'] as int,
                walletId: Value(t['wallet_id'] as String?),
                goalId: Value(t['goal_id'] as String?),
                categoryId: t['category_id'] as String,
                catatan: Value(t['catatan'] as String?),
                terjadiPada: t['terjadi_pada'] as int,
                sumber: Value(t['sumber'] as String),
                dibuatPada: t['dibuat_pada'] as int,
                diubahPada: t['diubah_pada'] as int,
                dihapusPada: Value(t['dihapus_pada'] as int?),
              ),
            );
      }

      for (final t in transfer) {
        await _db
            .into(_db.transfers)
            .insert(
              TransfersCompanion.insert(
                id: t['id'] as String,
                dariWalletId: t['dari_wallet_id'] as String,
                keWalletId: t['ke_wallet_id'] as String,
                nominal: t['nominal'] as int,
                catatan: Value(t['catatan'] as String?),
                terjadiPada: t['terjadi_pada'] as int,
                dibuatPada: t['dibuat_pada'] as int,
                diubahPada: t['diubah_pada'] as int,
                dihapusPada: Value(t['dihapus_pada'] as int?),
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
                nominal: k['nominal'] as int,
                catatan: Value(k['catatan'] as String?),
                terjadiPada: k['terjadi_pada'] as int,
                dibuatPada: k['dibuat_pada'] as int,
                diubahPada: k['diubah_pada'] as int,
                dihapusPada: Value(k['dihapus_pada'] as int?),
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
  Map<String, String> _settingsFromBackup(Object? nilai) {
    if (nilai is! Map) return const {};
    final results = <String, String>{};
    for (final entry in nilai.entries) {
      final kunci = entry.key;
      final isi = entry.value;
      if (kunci is! String || !keySettingsBackedUp.contains(kunci)) {
        continue;
      }
      if (isi is String) results[kunci] = isi;
    }
    return results;
  }

  List<Map<String, dynamic>> _list(Object? nilai) {
    if (nilai is! List) return const [];
    return nilai
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  Map<String, dynamic> _wallet(Wallet d) => {
    'id': d.id,
    'nama': d.nama,
    'tipe': d.tipe,
    'saldo_awal': d.saldoAwal,
    'ikon': d.ikon,
    'warna': d.warna,
    'urutan': d.urutan,
    'diarsipkan': d.diarsipkan,
    'dibuat_pada': d.dibuatPada,
    'diubah_pada': d.diubahPada,
    'dihapus_pada': d.dihapusPada,
  };

  Map<String, dynamic> _category(Category k) => {
    'id': k.id,
    'nama': k.nama,
    'tipe': k.tipe,
    'ikon': k.ikon,
    'warna': k.warna,
    'urutan': k.urutan,
    'bawaan': k.bawaan,
    'dibuat_pada': k.dibuatPada,
    'diubah_pada': k.diubahPada,
    'dihapus_pada': k.dihapusPada,
  };

  Map<String, dynamic> _transaction(Transaction t) => {
    'id': t.id,
    'tipe': t.tipe,
    'nominal': t.nominal,
    'wallet_id': t.walletId,
    'goal_id': t.goalId,
    'category_id': t.categoryId,
    'catatan': t.catatan,
    'terjadi_pada': t.terjadiPada,
    'sumber': t.sumber,
    'dibuat_pada': t.dibuatPada,
    'diubah_pada': t.diubahPada,
    'dihapus_pada': t.dihapusPada,
  };

  Map<String, dynamic> _transfer(Transfer t) => {
    'id': t.id,
    'dari_wallet_id': t.dariWalletId,
    'ke_wallet_id': t.keWalletId,
    'nominal': t.nominal,
    'catatan': t.catatan,
    'terjadi_pada': t.terjadiPada,
    'dibuat_pada': t.dibuatPada,
    'diubah_pada': t.diubahPada,
    'dihapus_pada': t.dihapusPada,
  };

  Map<String, dynamic> _target(SavingsGoal t) => {
    'id': t.id,
    'nama': t.nama,
    'target_nominal': t.targetNominal,
    'tenggat': t.tenggat,
    'ikon': t.ikon,
    'warna': t.warna,
    'tercapai_pada': t.tercapaiPada,
    'dibuat_pada': t.dibuatPada,
    'diubah_pada': t.diubahPada,
    'dihapus_pada': t.dihapusPada,
  };

  Map<String, dynamic> _contribution(SavingsContribution k) => {
    'id': k.id,
    'goal_id': k.goalId,
    'wallet_id': k.walletId,
    'nominal': k.nominal,
    'catatan': k.catatan,
    'terjadi_pada': k.terjadiPada,
    'dibuat_pada': k.dibuatPada,
    'diubah_pada': k.diubahPada,
    'dihapus_pada': k.dihapusPada,
  };
}
