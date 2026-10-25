/// Satu gelembung percakapan di Asisten.
///
/// Riwayat hidup di memori selama aplikasi berjalan dan hilang saat aplikasi
/// ditutup. Tidak pernah ditulis ke database.
enum PeranPesan { pengguna, asisten }

class ChatMessage {
  const ChatMessage({
    required this.peran,
    required this.teks,
    this.gagal = false,
  });

  const ChatMessage.pengguna(this.teks)
      : peran = PeranPesan.pengguna,
        gagal = false;

  const ChatMessage.asisten(this.teks)
      : peran = PeranPesan.asisten,
        gagal = false;

  const ChatMessage.galat(this.teks)
      : peran = PeranPesan.asisten,
        gagal = true;

  final PeranPesan peran;
  final String teks;

  /// True bila pesan ini pesan galat, bukan jawaban model.
  final bool gagal;

  bool get dariPengguna => peran == PeranPesan.pengguna;
}
