import 'package:acisku/services/ai/sumber_ai.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SumberAi ke peta dan kembali', () {
    test('semua bagian penting bertahan setelah bolak-balik', () {
      const asli = SumberAi(
        id: 'ai-1',
        penyedia: PenyediaAi.groq,
        label: 'Groq gratis',
        model: 'llama-3.3-70b-versatile',
        aktif: false,
      );

      final hasil = SumberAi.daftarDariJson(
        SumberAi.keJson(const [
          asli,
          SumberAi(
            id: 'ai-2',
            penyedia: PenyediaAi.google,
            label: 'Google cadangan',
            model: 'gemini-3.5-flash-lite',
          ),
        ]),
      );

      expect(hasil, hasLength(2));
      expect(hasil.first.id, 'ai-1');
      expect(hasil.first.penyedia, PenyediaAi.groq);
      expect(hasil.first.label, 'Groq gratis');
      expect(hasil.first.model, 'llama-3.3-70b-versatile');
      expect(hasil.first.aktif, isFalse);
      // Sumber kedua kembali aktif; nilai bawaan harus tetap `true`.
      expect(hasil.last.aktif, isTrue);
    });

    test('urutan daftar dipertahankan karena itu urutan percobaan', () {
      final daftar = [
        for (final kode in PenyediaAi.values)
          SumberAi(
            id: kode.kode,
            penyedia: kode,
            label: kode.nama,
            model: kode.contohModel,
          ),
      ];

      final hasil = SumberAi.daftarDariJson(SumberAi.keJson(daftar));

      expect(hasil.map((s) => s.penyedia).toList(), PenyediaAi.values);
    });
  });

  group('Membaca daftar yang tidak utuh', () {
    test('teks kosong atau bukan daftar menghasilkan daftar kosong', () {
      expect(SumberAi.daftarDariJson(null), isEmpty);
      expect(SumberAi.daftarDariJson('   '), isEmpty);
      expect(SumberAi.daftarDariJson('bukan json'), isEmpty);
      expect(SumberAi.daftarDariJson('{"id":"x"}'), isEmpty);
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

      final hasil = SumberAi.daftarDariJson(json);

      expect(hasil.map((s) => s.id).toList(), ['a', 'c']);
    });

    test('label kosong diganti nama penyedia, bukan dibiarkan kosong', () {
      final hasil = SumberAi.daftarDariJson(
        '[{"id":"a","penyedia":"openrouter","label":"  ","model":"m"}]',
      );

      expect(hasil.single.label, 'OpenRouter');
    });

    test('baris tanpa keterangan aktif dianggap aktif', () {
      final hasil = SumberAi.daftarDariJson(
        '[{"id":"a","penyedia":"google","label":"A","model":"m"}]',
      );

      expect(hasil.single.aktif, isTrue);
    });
  });

  group('Penyedia', () {
    test('hanya Google yang memakai bentuk sendiri, sisanya bentuk OpenAI', () {
      expect(PenyediaAi.google.pakaiBentukOpenAi, isFalse);
      for (final p in [
        PenyediaAi.groq,
        PenyediaAi.openRouter,
        PenyediaAi.deepSeek,
      ]) {
        expect(p.pakaiBentukOpenAi, isTrue, reason: p.nama);
      }
    });

    test('alamat endpoint memuat nama model yang diminta', () {
      expect(
        PenyediaAi.google.endpoint('gemini-x').toString(),
        contains('models/gemini-x:generateContent'),
      );
      for (final p in [
        PenyediaAi.groq,
        PenyediaAi.openRouter,
        PenyediaAi.deepSeek,
      ]) {
        final url = p.endpoint('model-x');
        expect(url.toString(), endsWith('/chat/completions'), reason: p.nama);
        expect(url.scheme, 'https', reason: p.nama);
        expect(url.host, isNotEmpty, reason: p.nama);
      }
    });

    test('kode penyedia stabil dan bisa dibaca kembali', () {
      for (final p in PenyediaAi.values) {
        expect(PenyediaAiInfo.dariKode(p.kode), p);
      }
      expect(PenyediaAiInfo.dariKode('tidak-ada'), isNull);
    });

    test('nama model yang aneh ditolak sebelum menyentuh jaringan', () {
      // Nama model diketik pengguna dan masuk ke lintasan URL untuk Google.
      for (final jahat in [
        '../../v1/models/x',
        'm?key=y',
        'm#frag',
        'm sesat',
        'm\u0000',
      ]) {
        expect(PenyediaAi.google.galatModel(jahat), isNotNull, reason: jahat);
      }
      // Garis miring juga tidak wajar untuk Google.
      expect(PenyediaAi.google.galatModel('a/b'), contains('"/"'));
    });

    test('nama model wajar diterima, termasuk model OpenRouter', () {
      expect(PenyediaAi.google.galatModel('gemini-3.5-flash-lite'), isNull);
      expect(PenyediaAi.groq.galatModel('llama-3.3-70b-versatile'), isNull);
      expect(
        PenyediaAi.openRouter.galatModel(
          'meta-llama/llama-3.3-70b-instruct:free',
        ),
        isNull,
      );
      expect(PenyediaAi.deepSeek.galatModel('deepseek-chat'), isNull);
      expect(PenyediaAi.google.galatModel('   '), isNotNull);
    });

    test('alamat permintaan tetap di host yang benar', () {
      final url = PenyediaAi.google.endpoint('gemini-3.5-flash-lite');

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
      expect(pesanGalatAi(401), contains('Kunci API ditolak'));
      expect(pesanGalatAi(403), contains('Kunci API ditolak'));
      expect(pesanGalatAi(429), contains('Kuota'));
      expect(pesanGalatAi(503), contains('bermasalah'));
      expect(pesanGalatAi(418), contains('418'));
    });
  });
}
