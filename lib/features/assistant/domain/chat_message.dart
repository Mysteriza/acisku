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
    this.penjawab,
  });

  const ChatMessage.pengguna(this.teks)
    : peran = PeranPesan.pengguna,
      gagal = false,
      penjawab = null;

  const ChatMessage.asisten(this.teks, {this.penjawab})
    : peran = PeranPesan.asisten,
      gagal = false;

  const ChatMessage.galat(this.teks)
    : peran = PeranPesan.asisten,
      gagal = true,
      penjawab = null;

  final PeranPesan peran;
  final String teks;

  /// True bila pesan ini pesan galat, bukan jawaban model.
  final bool gagal;

  /// Sumber yang menjawab, mis. `Groq · llama-3.3-70b-versatile`.
  ///
  /// `null` untuk pesan pengguna dan pesan galat: keduanya tidak berasal dari
  /// model, jadi menyebut penyedia di sana akan menyesatkan.
  final String? penjawab;

  bool get dariPengguna => peran == PeranPesan.pengguna;
}
