import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/errors/failure.dart';
import '../../features/assistant/domain/chat_message.dart';
import 'sumber_ai.dart';

/// Galat satu sumber beserta keputusan apakah sumber lain patut dicoba.
///
/// Dipisah dari [AiFailure] karena rotasi perlu tahu bedanya: kunci yang ditolak
/// tidak akan berubah walau dicoba sekali lagi, sedangkan kuota habis atau
/// jaringan putus bisa saja pulih nanti.
class GalatSumberAi implements Exception {
  const GalatSumberAi(this.pesan, {required this.cobaLain, this.jedaDetik});

  final String pesan;
  final bool cobaLain;

  /// Lama sumber ini sebaiknya dilewati. `null` berarti pakai jeda bawaan.
  final int? jedaDetik;
}

/// Mengirim satu permintaan ke satu sumber AI.
///
/// Hanya dua bentuk badan permintaan yang ditulis, sesuai dua bentuk API di
/// [PenyediaAiInfo.pakaiBentukOpenAi].
class PengirimAi {
  PengirimAi({http.Client? klien}) : _klien = klien ?? http.Client();

  final http.Client _klien;

  static const Duration _batasWaktu = Duration(seconds: 30);

  Future<String> kirim({
    required SumberAi sumber,
    required String kunci,
    required PermintaanAi permintaan,
  }) async {
    // Lapis terakhir sebelum menyentuh jaringan: sumber yang tersimpan bisa
    // berasal dari versi aplikasi lama atau preferensi yang disunting.
    final galatModel = sumber.penyedia.galatModel(sumber.model);
    if (galatModel != null) {
      throw GalatSumberAi(galatModel, cobaLain: true);
    }

    final badan = sumber.penyedia.pakaiBentukOpenAi
        ? _badanOpenAi(sumber.model, permintaan)
        : _badanGemini(permintaan);

    late final http.Response respons;
    try {
      respons = await _klien
          .post(
            sumber.penyedia.endpoint(sumber.model),
            headers: {
              'Content-Type': 'application/json',
              if (sumber.penyedia.pakaiBentukOpenAi)
                'Authorization': 'Bearer $kunci'
              else
                'x-goog-api-key': kunci,
            },
            body: jsonEncode(badan),
          )
          .timeout(_batasWaktu);
    } on Exception {
      throw const GalatSumberAi(
        'Tidak dapat menghubungi layanan AI. Periksa koneksi internet.',
        cobaLain: true,
      );
    }

    if (respons.statusCode != 200) {
      throw GalatSumberAi(
        pesanGalatAi(respons.statusCode),
        // Kunci salah tidak akan menjadi benar dengan dicoba ulang, tetapi
        // sumber lain tetap boleh dipakai.
        cobaLain: true,
        jedaDetik: respons.statusCode == 429 ? 300 : null,
      );
    }

    final Object? hasil;
    try {
      hasil = jsonDecode(respons.body);
    } on FormatException {
      throw GalatSumberAi(
        'Tanggapan ${sumber.penyedia.nama} tidak dikenali.',
        cobaLain: true,
      );
    }
    if (hasil is! Map<String, dynamic>) {
      throw GalatSumberAi(
        'Tanggapan ${sumber.penyedia.nama} tidak dikenali.',
        cobaLain: true,
      );
    }

    final teks = sumber.penyedia.pakaiBentukOpenAi
        ? _teksOpenAi(hasil)
        : _teksGemini(hasil);
    if (teks.isEmpty) {
      throw GalatSumberAi(
        '${sumber.penyedia.nama} tidak memberikan jawaban.',
        cobaLain: true,
      );
    }
    return teks;
  }

  Map<String, dynamic> _badanGemini(PermintaanAi p) => {
    'contents': [
      for (final pesan in p.riwayat)
        {
          'role': pesan.peran == PeranPesan.pengguna ? 'user' : 'model',
          'parts': [
            {'text': pesan.teks},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': p.prompt},
        ],
      },
    ],
    'generationConfig': {'temperature': p.suhu, 'maxOutputTokens': p.maxToken},
    if (p.systemInstruction != null)
      'systemInstruction': {
        'parts': [
          {'text': p.systemInstruction},
        ],
      },
  };

  Map<String, dynamic> _badanOpenAi(String model, PermintaanAi p) => {
    'model': model,
    'messages': [
      if (p.systemInstruction != null)
        {'role': 'system', 'content': p.systemInstruction},
      for (final pesan in p.riwayat)
        {
          'role': pesan.peran == PeranPesan.pengguna ? 'user' : 'assistant',
          'content': pesan.teks,
        },
      {'role': 'user', 'content': p.prompt},
    ],
    'temperature': p.suhu,
    'max_tokens': p.maxToken,
  };

  String _teksGemini(Map<String, dynamic> respons) {
    final kandidat = respons['candidates'];
    if (kandidat is! List || kandidat.isEmpty) return '';
    final isi = (kandidat.first as Map)['content'];
    if (isi is! Map) return '';
    final bagian = isi['parts'];
    if (bagian is! List) return '';
    return bagian
        .whereType<Map>()
        .map((p) => p['text'])
        .whereType<String>()
        .join()
        .trim();
  }

  String _teksOpenAi(Map<String, dynamic> respons) {
    final pilihan = respons['choices'];
    if (pilihan is! List || pilihan.isEmpty) return '';
    final pesan = (pilihan.first as Map)['message'];
    if (pesan is! Map) return '';
    final isi = pesan['content'];
    return isi is String ? isi.trim() : '';
  }
}
