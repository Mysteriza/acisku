import 'dart:convert';

import '../../features/assistant/domain/chat_message.dart';

/// Penyedia AI yang didukung.
///
/// Hanya ada dua bentuk permintaan yang perlu ditulis: Google punya REST
/// sendiri, sedangkan Groq, OpenRouter, dan DeepSeek semuanya memakai bentuk
/// `chat/completions` milik OpenAI. Karena itu empat penyedia cukup ditangani
/// dua pengirim — bukan empat implementasi yang isinya nyaris sama.
enum PenyediaAi { google, groq, openRouter, deepSeek }

extension PenyediaAiInfo on PenyediaAi {
  /// Nilai yang disimpan di preferensi. Jangan diubah: nilai lama akan hilang.
  String get kode => switch (this) {
    PenyediaAi.google => 'google',
    PenyediaAi.groq => 'groq',
    PenyediaAi.openRouter => 'openrouter',
    PenyediaAi.deepSeek => 'deepseek',
  };

  String get nama => switch (this) {
    PenyediaAi.google => 'Google AI',
    PenyediaAi.groq => 'Groq',
    PenyediaAi.openRouter => 'OpenRouter',
    PenyediaAi.deepSeek => 'DeepSeek',
  };

  bool get pakaiBentukOpenAi => this != PenyediaAi.google;

  /// Contoh nama model yang biasa dipakai.
  ///
  /// Ini **contoh**, bukan patokan: nama model berganti cukup sering, dan
  /// pengguna boleh mengetik nama lain. Jangan mengunci daftar di sini.
  String get contohModel => switch (this) {
    PenyediaAi.google => 'gemini-3.5-flash-lite',
    PenyediaAi.groq => 'llama-3.3-70b-versatile',
    PenyediaAi.openRouter => 'meta-llama/llama-3.3-70b-instruct:free',
    PenyediaAi.deepSeek => 'deepseek-chat',
  };

  /// Di mana kuncinya dibuat.
  String get alamatKunci => switch (this) {
    PenyediaAi.google => 'aistudio.google.com/apikey',
    PenyediaAi.groq => 'console.groq.com/keys',
    PenyediaAi.openRouter => 'openrouter.ai/keys',
    PenyediaAi.deepSeek => 'platform.deepseek.com/api_keys',
  };

  /// Satu kalimat jujur tentang ke mana data pergi.
  String get catatanPrivasi => switch (this) {
    PenyediaAi.google =>
      'Ringkasan keuangan Anda dikirim ke Google setiap kali bertanya.',
    PenyediaAi.groq =>
      'Ringkasan keuangan Anda dikirim ke Groq setiap bertanya.',
    PenyediaAi.openRouter =>
      'Ringkasan keuangan Anda dikirim ke OpenRouter dan penerus model yang '
          'dipilih di sana.',
    PenyediaAi.deepSeek =>
      'Ringkasan keuangan Anda dikirim ke DeepSeek setiap bertanya.',
  };

  /// Alasan nama model tidak boleh dipakai, atau `null` bila wajar.
  ///
  /// Nama model diketik pengguna dan (untuk Google) masuk ke lintasan URL.
  /// Karena itu bentuknya dibatasi: tanpa `/`, tanpa `..`, dan tanpa spasi —
  /// supaya tidak ada cara menulis nama yang memindahkan alamat permintaan.
  String? galatModel(String model) {
    final nama = model.trim();
    if (nama.isEmpty) return 'Nama model belum diisi.';
    if (nama.contains('..')) return 'Nama model tidak boleh berisi "..".';
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:/-]*$').hasMatch(nama)) {
      return 'Nama model hanya boleh huruf, angka, titik, garis miring, '
          'garis bawah, dan titik dua.';
    }
    if (!pakaiBentukOpenAi && nama.contains('/')) {
      return 'Nama model ${this.nama} tidak boleh berisi "/".';
    }
    return null;
  }

  Uri endpoint(String model) => switch (this) {
    PenyediaAi.google => Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      // Enkode sebagai lapis kedua: [galatModel] sudah menolak nama yang aneh.
      '${Uri.encodeComponent(model)}:generateContent',
    ),
    PenyediaAi.groq => Uri.parse(
      'https://api.groq.com/openai/v1/chat/completions',
    ),
    PenyediaAi.openRouter => Uri.parse(
      'https://openrouter.ai/api/v1/chat/completions',
    ),
    PenyediaAi.deepSeek => Uri.parse(
      'https://api.deepseek.com/v1/chat/completions',
    ),
  };

  static PenyediaAi? dariKode(String kode) {
    for (final p in PenyediaAi.values) {
      if (p.kode == kode) return p;
    }
    return null;
  }
}

/// Satu sumber AI yang disimpan pengguna.
///
/// Kuncinya **tidak** ada di sini: nilai rahasia hidup di Android Keystore
/// dengan kunci `ai_kunci_<id>_v1`. Objek ini hanya memuat hal yang boleh
/// dibaca siapa pun yang membuka preferensi.
class SumberAi {
  const SumberAi({
    required this.id,
    required this.penyedia,
    required this.label,
    required this.model,
    this.aktif = true,
  });

  final String id;
  final PenyediaAi penyedia;

  /// Nama yang dilihat pengguna, mis. "Groq gratis" atau "Google cadangan".
  final String label;
  final String model;
  final bool aktif;

  SumberAi salin({String? label, String? model, bool? aktif}) => SumberAi(
    id: id,
    penyedia: penyedia,
    label: label ?? this.label,
    model: model ?? this.model,
    aktif: aktif ?? this.aktif,
  );

  Map<String, dynamic> kePeta() => {
    'id': id,
    'penyedia': penyedia.kode,
    'label': label,
    'model': model,
    'aktif': aktif,
  };

  /// `null` bila salah satu bagian penting tidak dikenali — sumber yang rusak
  /// dilewati, bukan membuat seluruh daftar gagal dibaca.
  static SumberAi? dariPeta(Map<String, dynamic> peta) {
    final id = peta['id'];
    final kode = peta['penyedia'];
    final label = peta['label'];
    final model = peta['model'];
    if (id is! String || kode is! String || model is! String) return null;
    final penyedia = PenyediaAiInfo.dariKode(kode);
    if (penyedia == null) return null;
    return SumberAi(
      id: id,
      penyedia: penyedia,
      label: label is String && label.trim().isNotEmpty
          ? label.trim()
          : penyedia.nama,
      model: model.trim(),
      aktif: peta['aktif'] is bool ? peta['aktif'] as bool : true,
    );
  }

  static List<SumberAi> daftarDariJson(String? json) {
    if (json == null || json.trim().isEmpty) return const [];
    final Object? isi;
    try {
      isi = jsonDecode(json);
    } on FormatException {
      return const [];
    }
    if (isi is! List) return const [];

    return [
      for (final baris in isi)
        if (baris is Map<String, dynamic>) ?SumberAi.dariPeta(baris),
    ];
  }

  /// Bentuk yang disimpan di preferensi.
  static String keJson(List<SumberAi> daftar) =>
      jsonEncode([for (final s in daftar) s.kePeta()]);
}

/// Satu jawaban beserta sumber yang menghasilkannya.
class JawabanAi {
  const JawabanAi({required this.teks, required this.sumber});

  final String teks;

  /// `null` bila jawaban datang dari kunci Google lama (jalur tunggal).
  final SumberAi? sumber;
}

/// Pesan galat berbahasa Indonesia untuk kode status HTTP.
String pesanGalatAi(int status) => switch (status) {
  400 => 'Permintaan ditolak penyedia AI. Coba ubah pertanyaan Anda.',
  401 || 403 => 'Kunci API ditolak. Periksa kembali kuncinya.',
  404 => 'Model tidak tersedia untuk kunci ini.',
  429 => 'Kuota AI habis. Coba lagi nanti atau pakai sumber lain.',
  >= 500 => 'Layanan AI sedang bermasalah. Coba lagi.',
  _ => 'Permintaan gagal ($status). Coba lagi.',
};

/// Pesan yang dikirim ke model: satu permintaan pendek.
class PermintaanAi {
  const PermintaanAi({
    required this.prompt,
    this.riwayat = const [],
    this.systemInstruction,
    this.suhu = 0.4,
    this.maxToken = 1024,
  });

  final String prompt;
  final List<ChatMessage> riwayat;
  final String? systemInstruction;
  final double suhu;
  final int maxToken;
}
