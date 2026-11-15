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

/// Berkas database terbuka, tetapi isinya rusak.
///
/// Dipisah dari [DatabaseException] karena sebab dan jalan keluarnya berbeda:
/// kunci yang hilang tidak bisa dipulihkan, sedangkan data yang rusak bisa
/// diganti dari cadangan. Menampilkan pesan "kunci hilang" untuk berkas rusak
/// membuat pengguna menyerah padahal datanya masih ada di server.
class DatabaseRusakFailure extends AciskuFailure {
  const DatabaseRusakFailure()
    : super('Berkas data di perangkat ini rusak.');
}

/// Kegagalan layanan AI. Pesannya sudah berbahasa Indonesia dan tidak
/// membocorkan detail teknis.
class AiFailure extends AciskuFailure {
  const AiFailure(super.pesan);
}

/// Kegagalan operasi cadangan di server: token ditolak, cadangan tidak ada,
/// atau server tidak bisa dihubungi.
class RemoteBackupFailure extends AciskuFailure {
  const RemoteBackupFailure(super.pesan, {this.permanen = false});

  /// `true` bila mencoba lagi tidak akan berhasil tanpa tindakan pengguna.
  ///
  /// Token yang ditolak tidak akan menjadi benar dengan sendirinya, sedangkan
  /// jaringan mati akan pulih. Pembedaan ini menentukan apakah kegagalan
  /// dicatat untuk ditampilkan (permanen) atau dilewati diam-diam (sesaat).
  final bool permanen;
}

/// Dana tabungan tidak cukup untuk pengeluaran yang diminta.
///
/// Dipisah dari galat umum supaya formulir bisa menampilkan sisa dana yang
/// sebenarnya, bukan "gagal disimpan, coba lagi" yang tidak menjelaskan apa
/// pun. Nominalnya disebut karena pengguna perlu tahu batasnya.
class DanaTidakCukupFailure extends AciskuFailure {
  const DanaTidakCukupFailure(super.pesan);
}

/// PIN yang diketik tidak cocok dengan amplop cadangan.
/// Dipisah dari [RemoteBackupFailure] supaya layar pemulihan bisa menawarkan
/// jalan keluar yang jujur — PIN lama tidak bisa diganti atau direset — alih-alih
/// hanya menampilkan pesan galat seperti kegagalan jaringan.
class PinCadanganSalahFailure extends RemoteBackupFailure {
  const PinCadanganSalahFailure()
    : super('PIN lama tidak cocok dengan cadangan ini.');
}
