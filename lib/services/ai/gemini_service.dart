import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../core/crypto/key_manager.dart';
import '../../core/errors/failure.dart';
import '../../features/assistant/domain/chat_message.dart';
import 'asisten_prompt.dart';
import 'gemini_config.dart';

/// Klien Google AI (Gemini) dengan penyimpanan kunci terenkripsi.
class GeminiService {
  GeminiService({http.Client? klien, FlutterSecureStorage? penyimpanan})
    : _klien = klien ?? http.Client(),
      _penyimpanan = penyimpanan ?? const FlutterSecureStorage();

  final http.Client _klien;
  final FlutterSecureStorage _penyimpanan;

  Future<String?> bacaKunci() async {
    final kunci = await _penyimpanan.read(key: KunciAman.kunciAi);
    if (kunci == null || kunci.trim().isEmpty) return null;
    return kunci.trim();
  }

  Future<void> simpanKunci(String kunci) {
    return _penyimpanan.write(key: KunciAman.kunciAi, value: kunci.trim());
  }

  Future<void> hapusKunci() {
    return _penyimpanan.delete(key: KunciAman.kunciAi);
  }

  /// Mengirim satu permintaan pendek untuk memastikan kunci benar-benar bisa
  /// dipakai, bukan hanya berbentuk wajar.
  Future<void> ujiKoneksi() async {
    await _kirimTeks(
      prompt: 'Balas dengan satu kata: siap.',
      model: GeminiConfig.model,
    );
  }

  /// Percakapan asisten. [konteks] menjadi system instruction.
  Future<String> tanya({
    required String pertanyaan,
    required List<ChatMessage> riwayat,
    required Map<String, dynamic> konteks,
    String model = GeminiConfig.model,
  }) {
    return _kirimTeks(
      prompt: pertanyaan,
      model: model,
      systemInstruction: promptSistemAsisten(konteks),
      riwayat: riwayat,
      // Ngobrol cuma butuh 1–2 kalimat; batas kecil ini yang mencegah model
      // berpanjang lebar dan menghabiskan kuota. Suhu 0.7 cukup untuk gaya
      // santai tanpa membuat angka dari DATA ikut "kreatif".
      maxToken: 320,
      suhu: 0.7,
    );
  }

  Future<String> _kirimTeks({
    required String prompt,
    required String model,
    String? systemInstruction,
    List<ChatMessage> riwayat = const [],
    double suhu = 0.4,
    int maxToken = 1024,
  }) async {
    final kunci = await bacaKunci();
    if (kunci == null) {
      throw const AiFailure('API key Google AI belum diatur.');
    }

    final isi = <Map<String, dynamic>>[
      for (final pesan in riwayat)
        {
          'role': pesan.peran == PeranPesan.pengguna ? 'user' : 'model',
          'parts': [
            {'text': pesan.teks},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': prompt},
        ],
      },
    ];

    final badan = <String, dynamic>{
      'contents': isi,
      'generationConfig': {'temperature': suhu, 'maxOutputTokens': maxToken},
      if (systemInstruction != null)
        'systemInstruction': {
          'parts': [
            {'text': systemInstruction},
          ],
        },
    };

    final respons = await _post(model, kunci, badan);
    return _ambilTeks(respons);
  }

  Future<Map<String, dynamic>> _post(
    String model,
    String kunci,
    Map<String, dynamic> badan,
  ) async {
    late final http.Response respons;
    try {
      respons = await _klien
          .post(
            GeminiConfig.endpoint(model),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': kunci,
            },
            body: jsonEncode(badan),
          )
          .timeout(GeminiConfig.batasWaktu);
    } on Exception {
      throw const AiFailure(
        'Tidak dapat menghubungi layanan AI. Periksa koneksi internet.',
      );
    }

    if (respons.statusCode != 200) {
      throw AiFailure(GeminiConfig.pesanGalat(respons.statusCode));
    }

    final hasil = jsonDecode(respons.body);
    if (hasil is! Map<String, dynamic>) {
      throw const AiFailure('Tanggapan AI tidak dikenali.');
    }
    return hasil;
  }

  String _ambilTeks(Map<String, dynamic> respons) {
    final kandidat = respons['candidates'];
    if (kandidat is! List || kandidat.isEmpty) {
      throw const AiFailure('AI tidak memberikan jawaban.');
    }
    final isi = (kandidat.first as Map)['content'];
    if (isi is! Map) {
      throw const AiFailure('Jawaban AI kosong.');
    }
    final bagian = isi['parts'];
    if (bagian is! List) {
      throw const AiFailure('Jawaban AI kosong.');
    }
    final teks = bagian
        .whereType<Map>()
        .map((p) => p['text'])
        .whereType<String>()
        .join()
        .trim();
    if (teks.isEmpty) {
      throw const AiFailure('Jawaban AI kosong.');
    }
    return teks;
  }
}
