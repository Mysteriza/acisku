import 'dart:convert';

import 'package:acisku/services/ai/ai_sender.dart';
import 'package:acisku/services/ai/ai_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

SourceAi _source(ProviderAi provider, {String? model}) => SourceAi(
  id: 'x',
  provider: provider,
  label: provider.nama,
  model: model ?? provider.exampleModel,
);

void main() {
  const request = RequestAi(
    prompt: 'halo',
    systemInstruction: 'sistem',
    maxToken: 32,
    temperature: 0.5,
  );

  test('kunci Google dikirim di header, tidak di alamat', () async {
    late http.Request recorded;
    final sender = SenderAi(
      client: MockClient((r) async {
        recorded = r;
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

    final text = await sender.send(
      sumber: _source(ProviderAi.google),
      kunci: 'kunci-rahasia',
      request: request,
    );

    expect(text, 'siap');
    expect(recorded.headers['x-goog-api-key'], 'kunci-rahasia');
    expect(recorded.url.query, isEmpty);
    expect(recorded.url.toString(), isNot(contains('kunci-rahasia')));

    final badan = jsonDecode(recorded.body) as Map<String, dynamic>;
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
    late http.Request recorded;
    final sender = SenderAi(
      client: MockClient((r) async {
        recorded = r;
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

    final text = await sender.send(
      sumber: _source(ProviderAi.groq),
      kunci: 'kunci-groq',
      request: request,
    );

    expect(text, 'siap');
    expect(recorded.headers['Authorization'], 'Bearer kunci-groq');
    expect(
      recorded.url.toString(),
      'https://api.groq.com/openai/v1/chat/completions',
    );

    final badan = jsonDecode(recorded.body) as Map<String, dynamic>;
    expect(badan['model'], ProviderAi.groq.exampleModel);
    expect(badan['messages'], [
      {'role': 'system', 'content': 'sistem'},
      {'role': 'user', 'content': 'halo'},
    ]);
  });

  test(
    'kuota habis meminta jeda panjang dan sumber lain boleh dicoba',
    () async {
      final sender = SenderAi(
        client: MockClient((_) async => http.Response('{}', 429)),
      );

      await expectLater(
        sender.send(
          sumber: _source(ProviderAi.groq),
          kunci: 'k',
          request: request,
        ),
        throwsA(
          isA<ErrorSourceAi>()
              .having((e) => e.pauseSecond, 'jedaDetik', 300)
              .having((e) => e.tryOther, 'cobaLain', isTrue)
              .having((e) => e.message, 'pesan', contains('Kuota')),
        ),
      );
    },
  );

  test(
    'jaringan putus dilaporkan sebagai galat yang bisa dicoba ulang',
    () async {
      final sender = SenderAi(
        client: MockClient((_) async => throw http.ClientException('mati')),
      );

      await expectLater(
        sender.send(
          sumber: _source(ProviderAi.google),
          kunci: 'k',
          request: request,
        ),
        throwsA(
          isA<ErrorSourceAi>()
              .having((e) => e.tryOther, 'cobaLain', isTrue)
              .having((e) => e.message, 'pesan', contains('koneksi internet')),
        ),
      );
    },
  );

  test(
    'tanggapan tidak dikenali tidak menjadi jawaban kosong diam-diam',
    () async {
      final sender = SenderAi(
        client: MockClient(
          (_) async => http.Response('{"candidates":[]}', 200),
        ),
      );

      await expectLater(
        sender.send(
          sumber: _source(ProviderAi.google),
          kunci: 'k',
          request: request,
        ),
        throwsA(
          isA<ErrorSourceAi>().having(
            (e) => e.message,
            'pesan',
            contains('tidak memberikan jawaban'),
          ),
        ),
      );
    },
  );

  test('nama model tidak wajar ditolak tanpa menghubungi jaringan', () async {
    var called = 0;
    final sender = SenderAi(
      client: MockClient((_) async {
        called++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      sender.send(
        sumber: _source(ProviderAi.google, model: '../../v1/models/x'),
        kunci: 'k',
        request: request,
      ),
      throwsA(isA<ErrorSourceAi>()),
    );
    expect(called, 0);
  });
}
