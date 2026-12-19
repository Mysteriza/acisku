import 'package:acisku/core/crypto/key_manager.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/services/ai/ai_rotation.dart';
import 'package:acisku/services/ai/ai_sender.dart';
import 'package:acisku/services/ai/ai_source.dart';
import 'package:acisku/services/ai/ai_source_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake sender: notes the order of sources and answers according to the scenario.
class _SenderFake extends SenderAi {
  _SenderFake(this._behavior);

  final Future<String> Function(SourceAi sumber) _behavior;

  final List<String> urutan = [];

  @override
  Future<String> send({
    required SourceAi sumber,
    required String kunci,
    required RequestAi request,
  }) {
    urutan.add(sumber.id);
    return _behavior(sumber);
  }
}

SourceAi _source(String id, {ProviderAi provider = ProviderAi.groq}) =>
    SourceAi(
      id: id,
      provider: provider,
      label: 'Sumber $id',
      model: provider.exampleModel,
    );

const _request = RequestAi(prompt: 'halo');

void main() {
  late AppDatabase db;
  late SourceAiRepository repo;
  var time = DateTime(2026, 1, 1, 8);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.memory();
    repo = SourceAiRepository(settings: SettingsRepository(db));
    time = DateTime(2026, 1, 1, 8);
  });

  tearDown(() => db.close());

  RotationAi rotation(SenderAi sender) =>
      RotationAi(sumber: repo, sender: sender, now: () => time);

  Future<void> installSource(List<SourceAi> list) async {
    await repo.saveList(list);
    for (final s in list) {
      await repo.saveKey(s.id, 'kunci-${s.id}');
    }
  }

  group('Belum ada sumber', () {
    test('bertanya tanpa sumber memberi arahan, bukan diam', () async {
      final sender = _SenderFake((_) async => 'tidak dipakai');

      await expectLater(
        rotation(sender).ask(request: _request),
        throwsA(
          isA<AiFailure>().having(
            (e) => e.message,
            'pesan',
            contains('Pengaturan'),
          ),
        ),
      );
      expect(sender.urutan, isEmpty);
    });

    test('belum siap selama sumber tidak aktif atau tanpa kunci', () async {
      final r = rotation(_SenderFake((_) async => ''));
      expect(await r.availableYangReady(), isFalse);

      await repo.saveList([_source('mati').copy(active: false)]);
      await repo.saveKey('mati', 'ada');
      expect(await r.availableYangReady(), isFalse);

      await repo.saveList([_source('hidup')]);
      expect(await r.availableYangReady(), isFalse);

      await repo.saveKey('hidup', 'ada');
      expect(await r.availableYangReady(), isTrue);
    });
  });

  group('Migrasi kunci Google lama', () {
    test('kunci tunggal versi lama dipindahkan menjadi sumber', () async {
      await const FlutterSecureStorage().write(
        key: SecureKeys.keyAi,
        value: 'kunci-google-lama',
      );

      await repo.migrationKeyLama();

      final list = await repo.list();
      expect(list, hasLength(1));
      expect(list.single.provider, ProviderAi.google);
      expect(list.single.label, 'Google AI');
      expect(await repo.kunci(list.single.id), 'kunci-google-lama');
      // The old place was vacated so that there were no idle secrets.
      expect(
        await const FlutterSecureStorage().read(key: SecureKeys.keyAi),
        isNull,
      );
    });

    test('dipanggil ulang tidak menggandakan sumber', () async {
      await const FlutterSecureStorage().write(
        key: SecureKeys.keyAi,
        value: 'kunci-google-lama',
      );

      await repo.migrationKeyLama();
      await repo.migrationKeyLama();

      expect(await repo.list(), hasLength(1));
    });

    test('tanpa kunci lama tidak terjadi apa-apa', () async {
      await repo.migrationKeyLama();
      expect(await repo.list(), isEmpty);
    });

    test('sumber Google yang sudah ada tidak ditimpa', () async {
      await installSource([
        _source('punya-sendiri', provider: ProviderAi.google),
      ]);
      await const FlutterSecureStorage().write(
        key: SecureKeys.keyAi,
        value: 'kunci-google-lama',
      );

      await repo.migrationKeyLama();

      final list = await repo.list();
      expect(list, hasLength(2));
      expect(list.first.id, 'punya-sendiri');
      expect(await repo.kunci('punya-sendiri'), 'kunci-punya-sendiri');
      expect(list.last.label, contains('versi lama'));
    });
  });

  group('Urutan percobaan', () {
    test(
      'sumber pertama yang berhasil dipakai, sisanya tidak dihubungi',
      () async {
        await installSource([_source('a'), _source('b')]);
        final sender = _SenderFake((s) async => 'jawaban ${s.id}');

        final results = await rotation(sender).ask(request: _request);

        expect(results.text, 'jawaban a');
        expect(results.sumber?.id, 'a');
        expect(sender.urutan, ['a']);
      },
    );

    test('sumber yang tidak aktif atau tanpa kunci dilewati', () async {
      await repo.saveList([_source('mati').copy(active: false)]);
      await repo.saveKey('mati', 'ada');
      await repo.saveList([
        _source('mati').copy(active: false),
        _source('tanpa-kunci'),
      ]);
      await repo.save(_source('hidup'));
      await repo.saveKey('hidup', 'ada');

      final sender = _SenderFake((s) async => 'jawaban ${s.id}');
      final results = await rotation(sender).ask(request: _request);

      expect(sender.urutan, ['hidup']);
      expect(results.sumber?.id, 'hidup');
    });
  });

  group('Berpindah saat gagal', () {
    test('gagal di sumber pertama berpindah ke sumber kedua', () async {
      await installSource([_source('a'), _source('b')]);
      final sender = _SenderFake((s) async {
        if (s.id == 'a') {
          throw const ErrorSourceAi('Kuota habis.', tryOther: true);
        }
        return 'jawaban b';
      });

      final results = await rotation(sender).ask(request: _request);

      expect(results.text, 'jawaban b');
      expect(sender.urutan, ['a', 'b']);
    });

    test('semua gagal: galat menyebut setiap sumber yang dicoba', () async {
      await installSource([
        _source('a'),
        _source('b', provider: ProviderAi.openRouter),
      ]);
      final sender = _SenderFake(
        (_) async => throw const ErrorSourceAi(
          'Kunci API ditolak. Periksa kembali kuncinya.',
          tryOther: true,
        ),
      );

      await expectLater(
        rotation(sender).ask(request: _request),
        throwsA(
          isA<AiFailure>().having(
            (e) => e.message,
            'pesan',
            allOf(contains('Sumber a'), contains('Sumber b')),
          ),
        ),
      );
      expect(sender.urutan, ['a', 'b']);
    });

    test(
      'galat yang melarang percobaan lain menghentikan perpindahan',
      () async {
        await installSource([_source('a'), _source('b')]);
        final sender = _SenderFake(
          (_) async => throw const ErrorSourceAi('Berhenti.', tryOther: false),
        );

        await expectLater(
          rotation(sender).ask(request: _request),
          throwsA(isA<AiFailure>()),
        );
        expect(sender.urutan, ['a']);
      },
    );
  });

  group('Jeda setelah gagal', () {
    test(
      'sumber yang baru gagal dilewati, sumber sehat tetap dipakai',
      () async {
        await installSource([_source('a'), _source('b')]);
        final sender = _SenderFake((s) async {
          if (s.id == 'a') {
            throw const ErrorSourceAi('Kuota habis.', tryOther: true);
          }
          return 'jawaban b';
        });
        final r = rotation(sender);

        await r.ask(request: _request);
        await r.ask(request: _request);

        // 'a' is only tried once; after that go straight to 'b'.
        expect(sender.urutan, ['a', 'b', 'b']);
      },
    );

    test('jeda berakhir: sumber dicoba lagi setelah waktunya lewat', () async {
      await installSource([_source('a')]);
      var failed = true;
      final sender = _SenderFake((s) async {
        if (failed) throw const ErrorSourceAi('Sibuk.', tryOther: true);
        return 'pulih';
      });
      final r = rotation(sender);

      await expectLater(r.ask(request: _request), throwsA(isA<AiFailure>()));
      failed = false;
      // Before the pause expires: it still fails because the source is skipped.
      await expectLater(
        r.ask(request: _request),
        throwsA(
          isA<AiFailure>().having(
            (e) => e.message,
            'pesan',
            contains('sedang jeda'),
          ),
        ),
      );

      time = time.add(const Duration(minutes: 5));
      expect((await r.ask(request: _request)).text, 'pulih');
    });

    test('kuota habis memakai jeda panjang, bukan jeda bawaan', () async {
      await installSource([_source('a')]);
      final sender = _SenderFake(
        (_) async => throw const ErrorSourceAi(
          'Kuota habis.',
          tryOther: true,
          pauseSecond: 300,
        ),
      );
      final r = rotation(sender);

      await expectLater(r.ask(request: _request), throwsA(isA<AiFailure>()));

      // Still in the 300 second gap.
      time = time.add(const Duration(minutes: 4));
      await expectLater(r.ask(request: _request), throwsA(isA<AiFailure>()));
      expect(sender.urutan, ['a']);
    });
  });

  group('Penyimpanan sumber', () {
    test(
      'menyimpan ulang mengganti di tempat, bukan menambah baris baru',
      () async {
        await repo.save(_source('a'));
        await repo.save(_source('b'));
        await repo.save(_source('a').copy(label: 'Nama baru'));

        final list = await repo.list();
        expect(list.map((s) => s.id).toList(), ['a', 'b']);
        expect(list.first.label, 'Nama baru');
      },
    );

    test('menghapus sumber ikut menghapus kuncinya', () async {
      await installSource([_source('a')]);
      expect(await repo.kunci('a'), isNotNull);

      await repo.delete('a');

      expect(await repo.list(), isEmpty);
      expect(await repo.kunci('a'), isNull);
    });

    test(
      'kunci disimpan di namespace sendiri, bukan namespace database',
      () async {
        const keySource = 'ai_kunci_abc_v1';
        expect(SourceAiRepository.nameKey('abc'), keySource);
        // This name must not conflict with the application's own keys.
        expect(keySource, isNot(SecureKeys.keyAi));
        expect(keySource, isNot(SecureKeys.keyDatabase));

        await repo.saveKey('abc', 'rahasia');

        // It reads right in the name, and doesn't leak into the app lock.
        expect(
          await const FlutterSecureStorage().read(key: keySource),
          'rahasia',
        );
        expect(
          await const FlutterSecureStorage().read(key: SecureKeys.keyAi),
          isNull,
        );
      },
    );
  });
}
