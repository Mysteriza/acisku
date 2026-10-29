import 'package:acisku/core/crypto/key_manager.dart';
import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/errors/failure.dart';
import 'package:acisku/core/settings/settings_repository.dart';
import 'package:acisku/services/ai/pengirim_ai.dart';
import 'package:acisku/services/ai/rotasi_ai.dart';
import 'package:acisku/services/ai/sumber_ai.dart';
import 'package:acisku/services/ai/sumber_ai_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pengirim palsu: mencatat urutan sumber dan menjawab sesuai skenario.
class _PengirimPalsu extends PengirimAi {
  _PengirimPalsu(this._perilaku);

  final Future<String> Function(SumberAi sumber) _perilaku;

  final List<String> urutan = [];

  @override
  Future<String> kirim({
    required SumberAi sumber,
    required String kunci,
    required PermintaanAi permintaan,
  }) {
    urutan.add(sumber.id);
    return _perilaku(sumber);
  }
}

SumberAi _sumber(String id, {PenyediaAi penyedia = PenyediaAi.groq}) =>
    SumberAi(
      id: id,
      penyedia: penyedia,
      label: 'Sumber $id',
      model: penyedia.contohModel,
    );

const _permintaan = PermintaanAi(prompt: 'halo');

void main() {
  late AppDatabase db;
  late SumberAiRepository repo;
  var waktu = DateTime(2026, 1, 1, 8);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.memori();
    repo = SumberAiRepository(pengaturan: SettingsRepository(db));
    waktu = DateTime(2026, 1, 1, 8);
  });

  tearDown(() => db.close());

  RotasiAi rotasi(PengirimAi pengirim) =>
      RotasiAi(sumber: repo, pengirim: pengirim, sekarang: () => waktu);

  Future<void> pasangSumber(List<SumberAi> daftar) async {
    await repo.simpanDaftar(daftar);
    for (final s in daftar) {
      await repo.simpanKunci(s.id, 'kunci-${s.id}');
    }
  }

  group('Belum ada sumber', () {
    test('bertanya tanpa sumber memberi arahan, bukan diam', () async {
      final pengirim = _PengirimPalsu((_) async => 'tidak dipakai');

      await expectLater(
        rotasi(pengirim).tanya(permintaan: _permintaan),
        throwsA(
          isA<AiFailure>().having(
            (e) => e.pesan,
            'pesan',
            contains('Pengaturan'),
          ),
        ),
      );
      expect(pengirim.urutan, isEmpty);
    });

    test('belum siap selama sumber tidak aktif atau tanpa kunci', () async {
      final r = rotasi(_PengirimPalsu((_) async => ''));
      expect(await r.adaYangSiap(), isFalse);

      await repo.simpanDaftar([_sumber('mati').salin(aktif: false)]);
      await repo.simpanKunci('mati', 'ada');
      expect(await r.adaYangSiap(), isFalse);

      await repo.simpanDaftar([_sumber('hidup')]);
      expect(await r.adaYangSiap(), isFalse);

      await repo.simpanKunci('hidup', 'ada');
      expect(await r.adaYangSiap(), isTrue);
    });
  });

  group('Migrasi kunci Google lama', () {
    test('kunci tunggal versi lama dipindahkan menjadi sumber', () async {
      await const FlutterSecureStorage().write(
        key: KunciAman.kunciAi,
        value: 'kunci-google-lama',
      );

      await repo.migrasiKunciLama();

      final daftar = await repo.daftar();
      expect(daftar, hasLength(1));
      expect(daftar.single.penyedia, PenyediaAi.google);
      expect(daftar.single.label, 'Google AI');
      expect(await repo.kunci(daftar.single.id), 'kunci-google-lama');
      // Tempat lama dikosongkan supaya tidak ada rahasia menganggur.
      expect(
        await const FlutterSecureStorage().read(key: KunciAman.kunciAi),
        isNull,
      );
    });

    test('dipanggil ulang tidak menggandakan sumber', () async {
      await const FlutterSecureStorage().write(
        key: KunciAman.kunciAi,
        value: 'kunci-google-lama',
      );

      await repo.migrasiKunciLama();
      await repo.migrasiKunciLama();

      expect(await repo.daftar(), hasLength(1));
    });

    test('tanpa kunci lama tidak terjadi apa-apa', () async {
      await repo.migrasiKunciLama();
      expect(await repo.daftar(), isEmpty);
    });

    test('sumber Google yang sudah ada tidak ditimpa', () async {
      await pasangSumber([
        _sumber('punya-sendiri', penyedia: PenyediaAi.google),
      ]);
      await const FlutterSecureStorage().write(
        key: KunciAman.kunciAi,
        value: 'kunci-google-lama',
      );

      await repo.migrasiKunciLama();

      final daftar = await repo.daftar();
      expect(daftar, hasLength(2));
      expect(daftar.first.id, 'punya-sendiri');
      expect(await repo.kunci('punya-sendiri'), 'kunci-punya-sendiri');
      expect(daftar.last.label, contains('versi lama'));
    });
  });

  group('Urutan percobaan', () {
    test(
      'sumber pertama yang berhasil dipakai, sisanya tidak dihubungi',
      () async {
        await pasangSumber([_sumber('a'), _sumber('b')]);
        final pengirim = _PengirimPalsu((s) async => 'jawaban ${s.id}');

        final hasil = await rotasi(pengirim).tanya(permintaan: _permintaan);

        expect(hasil.teks, 'jawaban a');
        expect(hasil.sumber?.id, 'a');
        expect(pengirim.urutan, ['a']);
      },
    );

    test('sumber yang tidak aktif atau tanpa kunci dilewati', () async {
      await repo.simpanDaftar([_sumber('mati').salin(aktif: false)]);
      await repo.simpanKunci('mati', 'ada');
      await repo.simpanDaftar([
        _sumber('mati').salin(aktif: false),
        _sumber('tanpa-kunci'),
      ]);
      await repo.simpan(_sumber('hidup'));
      await repo.simpanKunci('hidup', 'ada');

      final pengirim = _PengirimPalsu((s) async => 'jawaban ${s.id}');
      final hasil = await rotasi(pengirim).tanya(permintaan: _permintaan);

      expect(pengirim.urutan, ['hidup']);
      expect(hasil.sumber?.id, 'hidup');
    });
  });

  group('Berpindah saat gagal', () {
    test('gagal di sumber pertama berpindah ke sumber kedua', () async {
      await pasangSumber([_sumber('a'), _sumber('b')]);
      final pengirim = _PengirimPalsu((s) async {
        if (s.id == 'a') {
          throw const GalatSumberAi('Kuota habis.', cobaLain: true);
        }
        return 'jawaban b';
      });

      final hasil = await rotasi(pengirim).tanya(permintaan: _permintaan);

      expect(hasil.teks, 'jawaban b');
      expect(pengirim.urutan, ['a', 'b']);
    });

    test('semua gagal: galat menyebut setiap sumber yang dicoba', () async {
      await pasangSumber([
        _sumber('a'),
        _sumber('b', penyedia: PenyediaAi.openRouter),
      ]);
      final pengirim = _PengirimPalsu(
        (_) async => throw const GalatSumberAi(
          'Kunci API ditolak. Periksa kembali kuncinya.',
          cobaLain: true,
        ),
      );

      await expectLater(
        rotasi(pengirim).tanya(permintaan: _permintaan),
        throwsA(
          isA<AiFailure>().having(
            (e) => e.pesan,
            'pesan',
            allOf(contains('Sumber a'), contains('Sumber b')),
          ),
        ),
      );
      expect(pengirim.urutan, ['a', 'b']);
    });

    test(
      'galat yang melarang percobaan lain menghentikan perpindahan',
      () async {
        await pasangSumber([_sumber('a'), _sumber('b')]);
        final pengirim = _PengirimPalsu(
          (_) async => throw const GalatSumberAi('Berhenti.', cobaLain: false),
        );

        await expectLater(
          rotasi(pengirim).tanya(permintaan: _permintaan),
          throwsA(isA<AiFailure>()),
        );
        expect(pengirim.urutan, ['a']);
      },
    );
  });

  group('Jeda setelah gagal', () {
    test(
      'sumber yang baru gagal dilewati, sumber sehat tetap dipakai',
      () async {
        await pasangSumber([_sumber('a'), _sumber('b')]);
        final pengirim = _PengirimPalsu((s) async {
          if (s.id == 'a') {
            throw const GalatSumberAi('Kuota habis.', cobaLain: true);
          }
          return 'jawaban b';
        });
        final r = rotasi(pengirim);

        await r.tanya(permintaan: _permintaan);
        await r.tanya(permintaan: _permintaan);

        // 'a' hanya dicoba sekali; sesudahnya langsung ke 'b'.
        expect(pengirim.urutan, ['a', 'b', 'b']);
      },
    );

    test('jeda berakhir: sumber dicoba lagi setelah waktunya lewat', () async {
      await pasangSumber([_sumber('a')]);
      var gagal = true;
      final pengirim = _PengirimPalsu((s) async {
        if (gagal) throw const GalatSumberAi('Sibuk.', cobaLain: true);
        return 'pulih';
      });
      final r = rotasi(pengirim);

      await expectLater(
        r.tanya(permintaan: _permintaan),
        throwsA(isA<AiFailure>()),
      );
      gagal = false;
      // Sebelum jeda habis: masih gagal karena sumber dilewati.
      await expectLater(
        r.tanya(permintaan: _permintaan),
        throwsA(
          isA<AiFailure>().having(
            (e) => e.pesan,
            'pesan',
            contains('sedang jeda'),
          ),
        ),
      );

      waktu = waktu.add(const Duration(minutes: 5));
      expect((await r.tanya(permintaan: _permintaan)).teks, 'pulih');
    });

    test('kuota habis memakai jeda panjang, bukan jeda bawaan', () async {
      await pasangSumber([_sumber('a')]);
      final pengirim = _PengirimPalsu(
        (_) async => throw const GalatSumberAi(
          'Kuota habis.',
          cobaLain: true,
          jedaDetik: 300,
        ),
      );
      final r = rotasi(pengirim);

      await expectLater(
        r.tanya(permintaan: _permintaan),
        throwsA(isA<AiFailure>()),
      );

      // Masih dalam jeda 300 detik.
      waktu = waktu.add(const Duration(minutes: 4));
      await expectLater(
        r.tanya(permintaan: _permintaan),
        throwsA(isA<AiFailure>()),
      );
      expect(pengirim.urutan, ['a']);
    });
  });

  group('Penyimpanan sumber', () {
    test(
      'menyimpan ulang mengganti di tempat, bukan menambah baris baru',
      () async {
        await repo.simpan(_sumber('a'));
        await repo.simpan(_sumber('b'));
        await repo.simpan(_sumber('a').salin(label: 'Nama baru'));

        final daftar = await repo.daftar();
        expect(daftar.map((s) => s.id).toList(), ['a', 'b']);
        expect(daftar.first.label, 'Nama baru');
      },
    );

    test('menghapus sumber ikut menghapus kuncinya', () async {
      await pasangSumber([_sumber('a')]);
      expect(await repo.kunci('a'), isNotNull);

      await repo.hapus('a');

      expect(await repo.daftar(), isEmpty);
      expect(await repo.kunci('a'), isNull);
    });

    test(
      'kunci disimpan di namespace sendiri, bukan namespace database',
      () async {
        const kunciSumber = 'ai_kunci_abc_v1';
        expect(SumberAiRepository.namaKunci('abc'), kunciSumber);
        // Nama ini tidak boleh bertabrakan dengan kunci milik aplikasi sendiri.
        expect(kunciSumber, isNot(KunciAman.kunciAi));
        expect(kunciSumber, isNot(KunciAman.kunciDatabase));

        await repo.simpanKunci('abc', 'rahasia');

        // Terbaca tepat di nama itu, dan tidak bocor ke kunci aplikasi.
        expect(
          await const FlutterSecureStorage().read(key: kunciSumber),
          'rahasia',
        );
        expect(
          await const FlutterSecureStorage().read(key: KunciAman.kunciAi),
          isNull,
        );
      },
    );
  });
}
