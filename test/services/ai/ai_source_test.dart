import 'package:acisku/services/ai/ai_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SumberAi ke peta dan kembali', () {
    test('semua bagian penting bertahan setelah bolak-balik', () {
      const original = SourceAi(
        id: 'ai-1',
        provider: ProviderAi.groq,
        label: 'Groq gratis',
        model: 'llama-3.3-70b-versatile',
        active: false,
      );

      final results = SourceAi.listFromJson(
        SourceAi.toJson(const [
          original,
          SourceAi(
            id: 'ai-2',
            provider: ProviderAi.google,
            label: 'Google cadangan',
            model: 'gemini-3.5-flash-lite',
          ),
        ]),
      );

      expect(results, hasLength(2));
      expect(results.first.id, 'ai-1');
      expect(results.first.provider, ProviderAi.groq);
      expect(results.first.label, 'Groq gratis');
      expect(results.first.model, 'llama-3.3-70b-versatile');
      expect(results.first.active, isFalse);
      // The second source is active again; The default value should remain `true`.
      expect(results.last.active, isTrue);
    });

    test('urutan daftar dipertahankan karena itu urutan percobaan', () {
      final list = [
        for (final code in ProviderAi.values)
          SourceAi(
            id: code.code,
            provider: code,
            label: code.nama,
            model: code.exampleModel,
          ),
      ];

      final results = SourceAi.listFromJson(SourceAi.toJson(list));

      expect(results.map((s) => s.provider).toList(), ProviderAi.values);
    });
  });

  group('Membaca daftar yang tidak utuh', () {
    test('teks kosong atau bukan daftar menghasilkan daftar kosong', () {
      expect(SourceAi.listFromJson(null), isEmpty);
      expect(SourceAi.listFromJson('   '), isEmpty);
      expect(SourceAi.listFromJson('bukan json'), isEmpty);
      expect(SourceAi.listFromJson('{"id":"x"}'), isEmpty);
    });

    test('baris rusak dilewati, baris sehat tetap terbaca', () {
      const json =
          '['
          '{"id":"a","penyedia":"groq","label":"A","model":"m"},'
          '{"penyedia":"groq","label":"tanpa id","model":"m"},'
          '{"id":"b","penyedia":"penyedia-asing","label":"B","model":"m"},'
          '{"id":"c","penyedia":"deepseek","label":"C","model":"m"},'
          '"bukan objek"'
          ']';

      final results = SourceAi.listFromJson(json);

      expect(results.map((s) => s.id).toList(), ['a', 'c']);
    });

    test('label kosong diganti nama penyedia, bukan dibiarkan kosong', () {
      final results = SourceAi.listFromJson(
        '[{"id":"a","penyedia":"openrouter","label":"  ","model":"m"}]',
      );

      expect(results.single.label, 'OpenRouter');
    });

    test('baris tanpa keterangan aktif dianggap aktif', () {
      final results = SourceAi.listFromJson(
        '[{"id":"a","penyedia":"google","label":"A","model":"m"}]',
      );

      expect(results.single.active, isTrue);
    });
  });

  group('Penyedia', () {
    test('hanya Google yang memakai bentuk sendiri, sisanya bentuk OpenAI', () {
      expect(ProviderAi.google.useShapeOpenAi, isFalse);
      for (final p in [
        ProviderAi.groq,
        ProviderAi.openRouter,
        ProviderAi.deepSeek,
      ]) {
        expect(p.useShapeOpenAi, isTrue, reason: p.nama);
      }
    });

    test('alamat endpoint memuat nama model yang diminta', () {
      expect(
        ProviderAi.google.endpoint('gemini-x').toString(),
        contains('models/gemini-x:generateContent'),
      );
      for (final p in [
        ProviderAi.groq,
        ProviderAi.openRouter,
        ProviderAi.deepSeek,
      ]) {
        final url = p.endpoint('model-x');
        expect(url.toString(), endsWith('/chat/completions'), reason: p.nama);
        expect(url.scheme, 'https', reason: p.nama);
        expect(url.host, isNotEmpty, reason: p.nama);
      }
    });

    test('kode penyedia stabil dan bisa dibaca kembali', () {
      for (final p in ProviderAi.values) {
        expect(ProviderAiInfo.fromCode(p.code), p);
      }
      expect(ProviderAiInfo.fromCode('tidak-ada'), isNull);
    });

    test('nama model yang aneh ditolak sebelum menyentuh jaringan', () {
      // The model name is typed by the user and entered into the URL path for Google.
      for (final evil in [
        '../../v1/models/x',
        'm?key=y',
        'm#frag',
        'm sesat',
        'm\u0000',
      ]) {
        expect(ProviderAi.google.errorModel(evil), isNotNull, reason: evil);
      }
      // Slashes are also unnatural for Google.
      expect(ProviderAi.google.errorModel('a/b'), contains('"/"'));
    });

    test('nama model wajar diterima, termasuk model OpenRouter', () {
      expect(ProviderAi.google.errorModel('gemini-3.5-flash-lite'), isNull);
      expect(ProviderAi.groq.errorModel('llama-3.3-70b-versatile'), isNull);
      expect(
        ProviderAi.openRouter.errorModel(
          'meta-llama/llama-3.3-70b-instruct:free',
        ),
        isNull,
      );
      expect(ProviderAi.deepSeek.errorModel('deepseek-chat'), isNull);
      expect(ProviderAi.google.errorModel('   '), isNotNull);
    });

    test('alamat permintaan tetap di host yang benar', () {
      final url = ProviderAi.google.endpoint('gemini-3.5-flash-lite');

      expect(url.host, 'generativelanguage.googleapis.com');
      expect(url.query, isEmpty);
      expect(url.fragment, isEmpty);
      expect(url.pathSegments, [
        'v1beta',
        'models',
        'gemini-3.5-flash-lite:generateContent',
      ]);
    });
  });

  group('Pesan galat untuk pengguna', () {
    test('kunci ditolak dan kuota habis dibedakan', () {
      expect(messageErrorAi(401), contains('Kunci API ditolak'));
      expect(messageErrorAi(403), contains('Kunci API ditolak'));
      expect(messageErrorAi(429), contains('Kuota'));
      expect(messageErrorAi(503), contains('bermasalah'));
      expect(messageErrorAi(418), contains('418'));
    });
  });
}
