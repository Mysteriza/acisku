/// Galat yang pesannya aman ditampilkan ke pengguna.
///
/// Tidak ada stack trace, nama tabel, atau detail internal yang boleh bocor
/// ke UI. Detail teknis hanya untuk log debug lokal.
sealed class AciskuFailure implements Exception {
  const AciskuFailure(this.pesan);

  /// Pesan berbahasa Indonesia yang siap ditampilkan.
  final String pesan;

  @override
  String toString() => pesan;
}

/// Passphrase salah atau berkas backup rusak.
///
/// Sengaja tidak dibedakan: membedakannya memberi tahu penyerang apakah
/// passphrase-nya mendekati benar.
class BackupAuthException extends AciskuFailure {
  const BackupAuthException()
      : super('Berkas backup rusak atau passphrase salah.');
}

/// Berkas bukan backup Acisku, atau versinya tidak dikenal.
class BackupFormatException extends AciskuFailure {
  const BackupFormatException(super.pesan);
}

/// Database tidak bisa dibuka. Biasanya kunci hilang atau berkas rusak.
class DatabaseException extends AciskuFailure {
  const DatabaseException() : super('Data tidak dapat dibuka.');
}

/// Kegagalan layanan AI. Pesannya sudah berbahasa Indonesia dan tidak
/// membocorkan detail teknis.
class AiFailure extends AciskuFailure {
  const AiFailure(super.pesan);
}

/// Kegagalan operasi Google Drive: izin ditolak, berkas hilang, atau
/// layanan menolak permintaan.
class DriveFailure extends AciskuFailure {
  const DriveFailure(super.pesan);
}
