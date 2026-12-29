/// A safe error message is displayed to the user.
///
/// No stack traces, table names, or internal details should be leaked
/// to UI. Technical details are for local debug log only.
sealed class AciskuFailure implements Exception {
  const AciskuFailure(this.message);

  /// Indonesian language messages ready to be displayed.
  final String message;

  @override
  String toString() => message;
}

/// The database cannot be opened. Usually the key is lost or the file is damaged.
class DatabaseException extends AciskuFailure {
  const DatabaseException() : super('Data tidak dapat dibuka.');
}

/// The database file opens, but its contents are corrupted.
///
/// Separated from [DatabaseException] because the cause and solution are different:
/// lost keys cannot be recovered, whereas damaged data can
/// replaced from backup. Displays a "lost key" message for corrupted files
/// makes users give up even though the data is still on the server.
class DatabaseBrokenFailure extends AciskuFailure {
  const DatabaseBrokenFailure() : super('Berkas data di perangkat ini rusak.');
}

/// AI service failure. The message is in Indonesian or not
/// divulge technical details.
class AiFailure extends AciskuFailure {
  const AiFailure(super.message);
}

/// Backup operation failure on server: token rejected, backup does not exist,
/// or the server cannot be contacted.
class RemoteBackupFailure extends AciskuFailure {
  const RemoteBackupFailure(super.message, {this.permanent = false});

  /// `true` retrying will not work without user action.
  ///
  /// A rejected token will not become correct by itself, whereas
  /// dead tissue will recover. This distinction determines what failure is
  /// noted for display (permanent) or silently skipped (momentary).
  final bool permanent;
}

/// A transfer between accounts cannot be executed safely.
///
/// Covers missing accounts, the same source and destination, and invalid
/// amounts. The message is safe to show directly in the form.
class TransferFailure extends AciskuFailure {
  const TransferFailure(super.message);
}

/// Local backup folder or file operation failed.
class LocalBackupFailure extends AciskuFailure {
  const LocalBackupFailure(super.message, {this.permanent = false});

  final bool permanent;
}

/// Savings funds are not sufficient for required expenses.
///
/// Separated from general errors so that the form can display the remaining funds
/// actually, it's not "saved failed, try again" which doesn't explain what
/// too. The amount is mentioned because users need to know the limit.
class FundNotEnoughFailure extends AciskuFailure {
  const FundNotEnoughFailure(super.message);
}

/// The PIN typed does not match the backup envelope.
/// Separated from [RemoteBackupFailure] so that the recovery screen can be offered
/// the honest way out — the old PIN cannot be changed or reset — instead
/// only displays error messages such as network failure.
class PinBackupWrongFailure extends RemoteBackupFailure {
  const PinBackupWrongFailure()
    : super('PIN lama tidak cocok dengan cadangan ini.');
}
