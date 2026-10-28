import 'package:acisku/services/voice/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Mesin pengenal palsu yang meniru perilaku **native** plugin:
///
/// - `startListening` menolak diam-diam (tanpa galat, tanpa status) bila flag
///   `listening` masih `true` — inilah sebab sesi kedua bisa tidak pernah mulai.
/// - `notifyListening(true)` hanya dikirim bila flag berubah.
/// - `cancel()` dan `stop()` sama-sama membersihkan flag itu.
class _SpeechPalsu extends SpeechToText {
  _SpeechPalsu() : super.withMethodChannel();

  void Function(String)? _status;
  void Function(SpeechRecognitionError)? _galat;
  void Function(SpeechRecognitionResult)? _kandidat;

  int kaliListen = 0;
  int kaliStop = 0;
  int kaliCancel = 0;
  int kaliLocales = 0;

  /// Meniru flag `listening` milik plugin.
  bool mendengar = false;

  /// Bila benar, pengenal menolak semua sesi baru.
  bool tolakSelalu = false;

  /// Bila benar, `listen` melempar.
  bool meledak = false;

  /// Jeda sebelum status `listening` dikirim, untuk meniru kanal yang lambat.
  Duration tundaStatus = Duration.zero;

  SpeechListenOptions? opsiTerakhir;

  /// Sama artinya dengan `isListening` milik plugin: mengikuti flag native.
  @override
  bool get isListening => mendengar;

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
    opsiTerakhir = listenOptions;
    if (meledak) throw Exception('mic rusak');
    if (tolakSelalu) return;
    // Native menolak tanpa kabar bila flag-nya masih menyala.
    if (mendengar) return;
    mendengar = true;
    _kandidat = onResult;
    if (tundaStatus == Duration.zero) {
      _status?.call('listening');
    } else {
      Future<void>.delayed(tundaStatus, () => _status?.call('listening'));
    }
  }

  @override
  Future<void> stop() async {
    kaliStop++;
    if (!mendengar) return;
    ucapkan('ucapan terakhir', akhir: true);
    tutupSesi();
  }

  @override
  Future<void> cancel() async {
    kaliCancel++;
    _kandidat = null;
    if (!mendengar) return;
    mendengar = false;
    _status?.call('notListening');
    _status?.call('done');
  }

  @override
  Future<List<LocaleName>> locales() async {
    kaliLocales++;
    return [LocaleName('en_US', 'English (United States)')];
  }

  void ucapkan(String teks, {bool akhir = false}) => _kandidat?.call(
    SpeechRecognitionResult([
      SpeechRecognitionWords(teks, null, 1),
    ], (akhir ? ResultType.finalResult : ResultType.partial).value),
  );

  void tutupSesi() {
    if (!mendengar) return;
    mendengar = false;
    _status?.call('notListening');
    _status?.call('done');
  }

  void kirimGalat(String pesan, {bool permanen = false}) =>
      _galat?.call(SpeechRecognitionError(pesan, permanen));
}

void main() {
  late _SpeechPalsu mesin;
  late SpeechService layanan;
  late int selesai;
  late List<String> galat;
  late List<String> teks;

  setUp(() {
    mesin = _SpeechPalsu();
    layanan = SpeechService(speech: mesin);
    selesai = 0;
    galat = [];
    teks = [];
  });

  Future<void> siapkan() =>
      layanan.siapkan(saatSelesai: () => selesai++, saatGalat: galat.add);

  test(
    'bahasa Indonesia dipatok, bukan diambil dari daftar perangkat',
    () async {
      await siapkan();
      await layanan.mulai(teks.add);

      expect(mesin.opsiTerakhir?.localeId, 'id_ID');
      expect(mesin.kaliLocales, 0);
    },
  );

  test('merekam memakai batas 30 detik dan jeda diam 2 detik', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    expect(mesin.opsiTerakhir?.listenFor, const Duration(seconds: 30));
    expect(mesin.opsiTerakhir?.pauseFor, const Duration(seconds: 2));
    expect(mesin.opsiTerakhir?.partialResults, isTrue);
  });

  test(
    'sesi yang tertinggal dilepas dulu, sehingga percobaan kedua tetap mulai',
    () async {
      await siapkan();

      // Keadaan nyata yang dulu membuat sesi kedua ditolak tanpa kabar: flag
      // native masih menyala walau sisi Dart menganggap sesi sudah selesai.
      mesin.mendengar = true;

      await layanan.mulai(teks.add);

      expect(mesin.kaliCancel, greaterThanOrEqualTo(1));
      expect(mesin.kaliListen, 1, reason: 'tidak perlu mengulang');
      expect(galat, isEmpty);

      mesin.ucapkan('beli makan ayam 17000', akhir: true);
      await Future<void>.delayed(Duration.zero);
      expect(teks.last, 'beli makan ayam 17000');
    },
  );

  test('hasil akhir menutup sesi tanpa membatalkan', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan ayam 17000', akhir: true);
    await Future<void>.delayed(Duration.zero);

    expect(mesin.kaliStop, 1);
    expect(selesai, 1);
  });

  test('hasil sementara tidak menutup sesi lebih awal', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan');
    await Future<void>.delayed(Duration.zero);

    expect(selesai, 0);
  });

  test('notListening menunggu hasil akhir, bukan langsung membuang', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan kwetiau 17000');
    mesin.tutupSesi();
    mesin.ucapkan('beli makan kwetiau 17000 pakai BRI', akhir: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(selesai, 1);
    expect(teks.last, 'beli makan kwetiau 17000 pakai BRI');
  });

  test('sesi tanpa hasil akhir tetap ditutup setelah menunggu', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan kwetiau');
    mesin.tutupSesi();
    await Future<void>.delayed(
      SpeechService.tungguHasilAkhir + const Duration(milliseconds: 300),
    );

    expect(selesai, 1);
    expect(teks.last, 'beli makan kwetiau');
  });

  test('dua sesi berurutan sama-sama berjalan', () async {
    await siapkan();

    await layanan.mulai(teks.add);
    mesin.ucapkan('jajan kopi 18000', akhir: true);
    await Future<void>.delayed(Duration.zero);

    await layanan.mulai(teks.add);
    mesin.ucapkan('beli bensin 50000', akhir: true);
    await Future<void>.delayed(Duration.zero);

    expect(mesin.kaliListen, 2);
    expect(selesai, 2);
    expect(teks.last, 'beli bensin 50000');
    expect(galat, isEmpty);
  });

  test('status listening yang terlambat tidak membuang sesi', () async {
    await siapkan();
    mesin.tundaStatus = const Duration(milliseconds: 300);

    await layanan.mulai(teks.add);

    expect(mesin.kaliListen, 1);
    expect(galat, isEmpty);

    mesin.ucapkan('beli makan 17000', akhir: true);
    await Future<void>.delayed(Duration.zero);
    expect(teks.last, 'beli makan 17000');
  });

  test('pengenal yang menolak terus dilaporkan dengan pesan jujur', () async {
    await siapkan();
    mesin.tolakSelalu = true;

    await layanan.mulai(teks.add);

    expect(mesin.kaliListen, 2, reason: 'satu percobaan ulang');
    expect(galat.single, contains('Mikrofon belum bisa dipakai'));
    expect(galat.single, isNot(contains('aplikasi lain')));
  });

  test('menekan tombol lagi memakai stop dan memakai hasil akhirnya', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    await layanan.berhenti();
    await Future<void>.delayed(Duration.zero);

    expect(mesin.kaliStop, 1);
    expect(teks.last, 'ucapan terakhir');
    expect(selesai, 1);
  });
  test('Batal melepas mikrofon tanpa memicu selesai', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    await layanan.batalkan();

    expect(mesin.kaliCancel, greaterThanOrEqualTo(1));
    expect(mesin.mendengar, isFalse);
    expect(selesai, 0);
  });

  test('galat tanpa ucapan tampil sebagai pesan Indonesia', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    mesin.kirimGalat('error_network');
    await Future<void>.delayed(Duration.zero);

    expect(galat.single, contains('koneksi'));
  });

  test('galat diabaikan bila ucapan sudah terbaca', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan ayam 17000');
    mesin.kirimGalat('error_no_match');
    await Future<void>.delayed(Duration.zero);

    expect(galat, isEmpty);
    expect(selesai, 1);
    expect(teks.last, 'beli makan ayam 17000');
  });

  test('galat bahasa menunjuk ke pengaturan paket bahasa', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    mesin.kirimGalat('error_language_unavailable');
    await Future<void>.delayed(Duration.zero);

    expect(galat.single, contains('paket bahasanya'));
  });

  test('mulai menyiapkan ulang sendiri bila belum siap', () async {
    await layanan.mulai(teks.add);

    expect(mesin.kaliListen, 1);
    expect(galat, isEmpty);
  });

  test('mesin yang melempar galat melapor tanpa menggantung', () async {
    await siapkan();
    mesin.meledak = true;
    await layanan.mulai(teks.add);

    expect(galat.single, contains('tidak bisa dimulai'));

    mesin.meledak = false;
    await layanan.mulai(teks.add);
    mesin.ucapkan('beli makan 15000', akhir: true);
    await Future<void>.delayed(Duration.zero);
    expect(selesai, 1);
  });
}
