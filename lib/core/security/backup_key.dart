import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backup/backup_crypto.dart';

/// Reserve key for the currently open session.
///
/// The key is derived from the PIN when the user opens the application (or creates a PIN),
/// then stored in memory only — never to disk and not included
/// reserve. That way backing up doesn't require asking for the PIN repeatedly,
/// but the lock is lost once the app is locked or closed.
class BackupKeySession extends Notifier<BackupKey?> {
  @override
  BackupKey? build() => null;

  void save(BackupKey kunci) => state = kunci;

  void forget() => state = null;
}

final backupKeyProvider = NotifierProvider<BackupKeySession, BackupKey?>(
  BackupKeySession.new,
);
