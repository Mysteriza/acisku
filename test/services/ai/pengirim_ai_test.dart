import 'dart:convert';

import 'package:acisku/services/ai/pengirim_ai.dart';
import 'package:acisku/services/ai/sumber_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

SumberAi _sumber(PenyediaAi penyedia, {String? model}) => SumberAi(
  id: 'x',
  penyedia: penyedia,
  label: penyedia.nama,
  model: model ?? penyedia.contohModel,
);

void main() {
  const permintaan = PermintaanAi(
    prompt: 'halo',
    systemInstruction: 'sistem',
    maxToken: 32,
    suhu: 0.5,
  );

  test('kunci Google dikirim di header, tidak di alamat', () async {
    late http.Request tercatat;
    final pengirim = PengirimAi(
      klien: MockClient((r) async {
        tercatat = r;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'siap'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      }),
    );

    final teks = await pengirim.kirim(
      sumber: _sumber(PenyediaAi.google),
      kunci: 'kunci-rahasia',
      permintaan: permintaan,
    );

    expect(teks, 'siap');
    expect(tercatat.headers['x-goog-api-key'], 'kunci-rahasia');
    expect(tercatat.url.query, isEmpty);
    expect(tercatat.url.toString(), isNot(contains('kunci-rahasia')));

    final badan = jsonDecode(tercatat.body) as Map<String, dynamic>;
    expect(badan['generationConfig'], {
      'temperature': 0.5,
      'maxOutputTokens': 32,
    });
    expect(badan['systemInstruction'], isA<Map<String, dynamic>>());
    expect((badan['contents'] as List).last, {
      'role': 'user',
      'parts': [
        {'text': 'halo'},
      ],
    });
  });

  test('Groq memakai bentuk OpenAI dan Bearer', () async {
    late http.Request tercatat;
    final pengirim = PengirimAi(
      klien: MockClient((r) async {
        tercatat = r;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': ' siap '},
              },
            ],
          }),
          200,
        );
      }),
    );

    final teks = await pengirim.kirim(
      sumber: _sumber(PenyediaAi.groq),
      kunci: 'kunci-groq',
      permintaan: permintaan,
    );

    expect(teks, 'siap');
    expect(tercatat.headers['Authorization'], 'Bearer kunci-groq');
    expect(
      tercatat.url.toString(),
      'https://api.groq.com/openai/v1/chat/completions',
    );

    final badan = jsonDecode(tercatat.body) as Map<String, dynamic>;
    expect(badan['model'], PenyediaAi.groq.contohModel);
    expect(badan['messages'], [
      {'role': 'system', 'content': 'sistem'},
      {'role': 'user', 'content': 'halo'},
    ]);
  });

  test(
    'kuota habis meminta jeda panjang dan sumber lain boleh dicoba',
    () async {
      final pengirim = PengirimAi(
        klien: MockClient((_) async => http.Response('{}', 429)),
      );

      await expectLater(
        pengirim.kirim(
          sumber: _sumber(PenyediaAi.groq),
          kunci: 'k',
          permintaan: permintaan,
        ),
        throwsA(
          isA<GalatSumberAi>()
              .having((e) => e.jedaDetik, 'jedaDetik', 300)
              .having((e) => e.cobaLain, 'cobaLain', isTrue)
              .having((e) => e.pesan, 'pesan', contains('Kuota')),
        ),
      );
    },
  );

  test(
    'jaringan putus dilaporkan sebagai galat yang bisa dicoba ulang',
    () async {
      final pengirim = PengirimAi(
        klien: MockClient((_) async => throw http.ClientException('mati')),
      );

      await expectLater(
        pengirim.kirim(
          sumber: _sumber(PenyediaAi.google),
          kunci: 'k',
          permintaan: permintaan,
        ),
        throwsA(
          isA<GalatSumberAi>()
              .having((e) => e.cobaLain, 'cobaLain', isTrue)
              .having((e) => e.pesan, 'pesan', contains('koneksi internet')),
        ),
      );
    },
  );

  test(
    'tanggapan tidak dikenali tidak menjadi jawaban kosong diam-diam',
    () async {
      final pengirim = PengirimAi(
        klien: MockClient((_) async => http.Response('{"candidates":[]}', 200)),
      );

      await expectLater(
        pengirim.kirim(
          sumber: _sumber(PenyediaAi.google),
          kunci: 'k',
          permintaan: permintaan,
        ),
        throwsA(
          isA<GalatSumberAi>().having(
            (e) => e.pesan,
            'pesan',
            contains('tidak memberikan jawaban'),
          ),
        ),
      );
    },
  );

  test('nama model tidak wajar ditolak tanpa menghubungi jaringan', () async {
    var dipanggil = 0;
    final pengirim = PengirimAi(
      klien: MockClient((_) async {
        dipanggil++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      pengirim.kirim(
        sumber: _sumber(PenyediaAi.google, model: '../../v1/models/x'),
        kunci: 'k',
        permintaan: permintaan,
      ),
      throwsA(isA<GalatSumberAi>()),
    );
    expect(dipanggil, 0);
  });
}
