import 'dart:async';

import 'package:acisku/services/voice/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Mesin pengenal palsu yang bisa memicu status dan hasil seperti Android.
class _SpeechPalsu extends SpeechToText {
  _SpeechPalsu() : super.withMethodChannel();

  void Function(String)? _status;
  void Function(SpeechRecognitionError)? _galat;
  void Function(String)? _hasil;

  int kaliListen = 0;
  int kaliStop = 0;
  int kaliCancel = 0;
  bool bolehListen = true;
  SpeechListenOptions? opsiTerakhir;
  Duration? jedaDiubah;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    debugLogging = false,
    Duration finalTimeout = const Duration(seconds: 2),
    List<SpeechConfigOption>? options,
  }) async {
    _galat = onError;
    _status = onStatus;
    return true;
  }

  @override
  Future<dynamic> listen({
    SpeechResultListener? onResult,
    Duration? listenFor,
    Duration? pauseFor,
    String? localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    cancelOnError = false,
    partialResults = true,
    onDevice = false,
    ListenMode listenMode = ListenMode.confirmation,
    sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    kaliListen++;
    if (!bolehListen) throw Exception('mic busy');
    opsiTerakhir = listenOptions;
    _hasil = (teks) => onResult?.call(
      SpeechRecognitionResult([
        SpeechRecognitionWords(teks, null, 1),
      ], ResultType.finalResult.value),
    );
  }

  @override
  Future<void> stop() async {
    kaliStop++;
    // Mesin sungguhan mengirim hasil akhir lalu status `done`.
    _hasil?.call('ucapan terakhir');
    _status?.call('done');
  }

  @override
  Future<void> cancel() async {
    kaliCancel++;
    _status?.call('notListening');
  }

  @override
  void changePauseFor(Duration pauseFor) {
    jedaDiubah = pauseFor;
  }

  @override
  Future<List<LocaleName>> locales() async {
    if (gantungLocale) {
      // Meniru perangkat yang tidak menjawab daftar bahasa sama sekali.
      return Completer<List<LocaleName>>().future;
    }
    return daftarLocale;
  }

  bool gantungLocale = false;

  /// Perangkat yang tidak menyediakan bahasa Indonesia sama sekali.
  List<LocaleName> daftarLocale = [
    LocaleName('en_US', 'English (United States)'),
    LocaleName('id_ID', 'Bahasa Indonesia'),
  ];

  void kirimStatus(String status) => _status?.call(status);
  void ucapkan(String teks) => _hasil?.call(teks);
  void kirimGalat(String pesan, {bool permanen = false}) =>
      _galat?.call(SpeechRecognitionError(pesan, permanen));
}

void main() {
  late _SpeechPalsu mesin;
  late SpeechService layanan;
  var selesai = 0;
  final galat = <String>[];
  final teks = <String>[];

  setUp(() {
    mesin = _SpeechPalsu();
    layanan = SpeechService(speech: mesin);
    selesai = 0;
    galat.clear();
    teks.clear();
  });

  Future<void> siapkan() =>
      layanan.siapkan(saatSelesai: () => selesai++, saatGalat: galat.add);

  test('sesi ditutup sendiri ketika mesin melapor selesai', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    mesin.kirimStatus('done');
    await Future<void>.delayed(Duration.zero);

    // `cancel` wajib dipanggil supaya sesi berikutnya tidak tertahan.
    expect(mesin.kaliCancel, 1);
    expect(selesai, 1);
  });

  test('sesi kedua tetap berjalan setelah sesi pertama selesai', () async {
    await siapkan();

    await layanan.mulai(teks.add);
    mesin.kirimStatus('notListening');
    mesin.kirimStatus('done');
    await Future<void>.delayed(Duration.zero);

    await layanan.mulai(teks.add);
    mesin.kirimStatus('done');
    await Future<void>.delayed(Duration.zero);

    // Bug lama: percobaan kedua tidak pernah menghasilkan apa pun.
    expect(mesin.kaliListen, 2);
    expect(selesai, 2);
  });

  test('notListening saja tetap menutup sesi setelah jeda singkat', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    // Mesin berhenti mendengarkan; hasil akhirnya bisa menyusul.
    mesin.kirimStatus('notListening');
    await Future<void>.delayed(const Duration(milliseconds: 900));

    expect(selesai, 1);
    expect(mesin.kaliCancel, 1);
  });

  test(
    'menekan tombol lagi memakai stop dan menghasilkan hasil akhir',
    () async {
      await siapkan();
      await layanan.mulai(teks.add);
      await layanan.berhenti();

      expect(mesin.kaliStop, 1);
      expect(teks, ['ucapan terakhir']);
      expect(selesai, 1);
    },
  );

  test('Batal membuang sesi tanpa memicu selesai', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    await layanan.batalkan();

    expect(mesin.kaliCancel, greaterThanOrEqualTo(1));
    expect(selesai, 0);
  });

  test('galat tanpa hasil tampil sebagai pesan Indonesia', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    mesin.kirimGalat('error_network');
    await Future<void>.delayed(Duration.zero);

    expect(galat.single, contains('koneksi'));
    expect(selesai, 0);
    expect(mesin.kaliCancel, 1);
  });

  test('galat setelah ada ucapan tetap dipakai, bukan dibuang', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    mesin.ucapkan('beli kopi 25rb pake tunai');
    // Android sering melaporkan no_match tepat setelah sebagian ucapan dikenali.
    mesin.kirimGalat('error_no_match');
    await Future<void>.delayed(Duration.zero);

    expect(selesai, 1);
    expect(galat, isEmpty);
    expect(teks.last, 'beli kopi 25rb pake tunai');
  });

  test('galat sementara diulang otomatis, bukan menutup lembar', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    // Recognizer belum siap dan belum sempat bicara: putaran pertama gagal.
    mesin.kirimGalat('error_no_match');
    await Future<void>.delayed(const Duration(milliseconds: 500));

    // Sesi dimulai lagi dan tidak ada pesan galat yang ditampilkan.
    expect(mesin.kaliListen, 2);
    expect(galat, isEmpty);
    expect(selesai, 0);
  });

  test('galat permanen tetap dilaporkan tanpa diulang', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    mesin.kirimGalat('error_permission');
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(mesin.kaliListen, 1);
    expect(galat.single, contains('Izin mikrofon'));
  });

  test('locale Indonesia dipakai bila perangkat punya', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    expect(mesin.opsiTerakhir?.localeId, 'id_ID');
  });

  test('locale tidak dipaksa bila perangkat tidak punya bahasa Indonesia', () async {
    mesin.daftarLocale = [LocaleName('en_US', 'English (US)')];
    await siapkan();
    await layanan.mulai(teks.add);

    // Memaksa id_ID di perangkat tanpa modelnya membuat rekaman gagal seketika.
    expect(mesin.opsiTerakhir?.localeId, isNull);
  });

  test('mesin tetap siap walau daftar bahasa menggantung', () async {
    mesin.gantungLocale = true;
    final jam = Stopwatch()..start();

    final hasil = await layanan.siapkan(
      saatSelesai: () => selesai++,
      saatGalat: galat.add,
    );
    jam.stop();

    // Penyiapan mikrofon tidak boleh ikut tertahan oleh panggilan platform itu.
    expect(hasil, isTrue);
    expect(jam.elapsed, lessThan(const Duration(seconds: 5)));

    await layanan.mulai(teks.add);
    expect(mesin.kaliListen, 1);
  });
  test('mulai menyiapkan ulang sendiri bila belum siap', () async {
    // Belum pernah dipanggil siapkan sama sekali.
    await layanan.mulai(teks.add);

    expect(mesin.kaliListen, 1);
    expect(galat, isEmpty);
  });

  test('opsi merekam memakai locale Indonesia dan hasil parsial', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    // Galat ditangani sendiri supaya teks yang sudah dikenali tidak dibuang.
    expect(mesin.opsiTerakhir?.cancelOnError, isFalse);
    expect(mesin.opsiTerakhir?.partialResults, isTrue);
  });

  test('jeda diam awal longgar, lalu dipersingkat setelah ada kata', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    // Sebelum ada kata, beri waktu untuk mulai bicara.
    expect(mesin.opsiTerakhir?.pauseFor, const Duration(seconds: 7));

    mesin.ucapkan('beli kopi');

    // Setelah kata pertama, sisa kalimat tidak perlu menunggu lama.
    expect(mesin.jedaDiubah, const Duration(milliseconds: 1500));
    expect(mesin.kaliListen, 1);
  });

  test(
    'mesin yang menolak listen tidak meninggalkan sesi menggantung',
    () async {
      await siapkan();
      mesin.bolehListen = false;
      await layanan.mulai(teks.add);

      expect(galat.single, contains('tidak merespons'));

      // Percobaan berikutnya harus bisa berjalan lagi.
      mesin.bolehListen = true;
      await layanan.mulai(teks.add);
      mesin.kirimStatus('done');
      await Future<void>.delayed(Duration.zero);
      expect(selesai, 1);
    },
  );
}
