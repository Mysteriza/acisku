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

/// Database tidak bisa dibuka. Biasanya kunci hilang atau berkas rusak.
class DatabaseException extends AciskuFailure {
  const DatabaseException() : super('Data tidak dapat dibuka.');
}

/// Kegagalan layanan AI. Pesannya sudah berbahasa Indonesia dan tidak
/// membocorkan detail teknis.
class AiFailure extends AciskuFailure {
  const AiFailure(super.pesan);
}

/// Kegagalan operasi cadangan di server: token ditolak, cadangan tidak ada,
/// atau server tidak bisa dihubungi.
class RemoteBackupFailure extends AciskuFailure {
  const RemoteBackupFailure(super.pesan);
}

/// PIN yang diketik tidak cocok dengan amplop cadangan.
///
/// Dipisah dari [RemoteBackupFailure] supaya layar pemulihan bisa menawarkan
/// jalan keluar yang jujur — PIN lama tidak bisa diganti atau direset — alih-alih
/// hanya menampilkan pesan galat seperti kegagalan jaringan.
class PinCadanganSalahFailure extends RemoteBackupFailure {
  const PinCadanganSalahFailure()
    : super('PIN lama tidak cocok dengan cadangan ini.');
}
