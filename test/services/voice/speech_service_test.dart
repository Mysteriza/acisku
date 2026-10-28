import 'package:acisku/services/voice/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Mesin pengenal palsu yang meniru urutan kejadian plugin di Android:
/// `listening` → hasil sementara → hasil akhir → `notListening` → `done`.
class _SpeechPalsu extends SpeechToText {
  _SpeechPalsu() : super.withMethodChannel();

  void Function(String)? _status;
  void Function(SpeechRecognitionError)? _galat;
  void Function(SpeechRecognitionResult)? _kandidat;

  int kaliListen = 0;
  int kaliStop = 0;
  int kaliCancel = 0;

  /// Berapa kali daftar bahasa perangkat diminta.
  ///
  /// Harus tetap nol: memanggilnya membuat mikrofon menunggu, dan pada HP
  /// berbahasa Inggris membuat pengenalan jatuh ke bahasa sistem.
  int kaliLocales = 0;

  /// Jumlah percobaan `listen` pertama yang ditolak **tanpa kabar apa pun**,
  /// seperti plugin saat sesi sebelumnya belum benar-benar tertutup.
  int tolakDiamKali = 0;

  /// Bila benar, `listen` melempar seperti mesin yang benar-benar bermasalah.
  bool meledak = false;

  SpeechListenOptions? opsiTerakhir;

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
    if (tolakDiamKali > 0) {
      tolakDiamKali--;
      return;
    }
    _kandidat = onResult;
    _status?.call('listening');
  }

  @override
  Future<void> stop() async {
    kaliStop++;
    // `stop` meminta hasil akhir: mesin mengirimnya, lalu menutup sesi.
    ucapkan('ucapan terakhir', akhir: true);
    tutupSesi();
  }

  @override
  Future<void> cancel() async {
    kaliCancel++;
    _kandidat = null;
    _status?.call('notListening');
  }

  @override
  Future<List<LocaleName>> locales() async {
    kaliLocales++;
    return [LocaleName('en_US', 'English (United States)')];
  }

  /// Hasil pengenalan. Tanpa [akhir] ia bertindak sebagai hasil sementara.
  void ucapkan(String teks, {bool akhir = false}) => _kandidat?.call(
    SpeechRecognitionResult([
      SpeechRecognitionWords(teks, null, 1),
    ], (akhir ? ResultType.finalResult : ResultType.partial).value),
  );

  /// Android menutup sesi dengan `notListening` lalu `done`.
  void tutupSesi() {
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

      // HP berbahasa Inggris hanya mendaftarkan en_US. Kalau locale mengikuti
      // daftar itu, ucapan Indonesia dikenali sebagai bahasa Inggris.
      expect(mesin.opsiTerakhir?.localeId, 'id_ID');
      expect(mesin.kaliLocales, 0);
    },
  );

  test('merekam memakai batas 30 detik dan jeda diam 3 detik', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    expect(mesin.opsiTerakhir?.listenFor, const Duration(seconds: 30));
    expect(mesin.opsiTerakhir?.pauseFor, const Duration(seconds: 3));
    expect(mesin.opsiTerakhir?.partialResults, isTrue);
  });

  test('hasil akhir menutup sesi tanpa membatalkannya', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan ayam 17000', akhir: true);
    await Future<void>.delayed(Duration.zero);

    // `cancel` membuang hasil akhir dan memutus sambungan pengenal — itulah
    // sebabnya jeda panjang dan lembar yang diam.
    expect(mesin.kaliCancel, 0);
    expect(selesai, 1);
    expect(teks.last, 'beli makan ayam 17000');
  });

  test('hasil sementara tidak menutup sesi lebih awal', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan');
    await Future<void>.delayed(Duration.zero);

    expect(selesai, 0);
    expect(mesin.kaliCancel, 0);
  });

  test(
    'notListening menunggu hasil akhir, bukan langsung membuang ucapan',
    () async {
      await siapkan();
      await layanan.mulai(teks.add);

      mesin.ucapkan('beli makan kwetiau 17000');
      mesin.tutupSesi();
      // Hasil akhir datang setelah status penutup, seperti di Android.
      mesin.ucapkan('beli makan kwetiau 17000 pakai BRI', akhir: true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(selesai, 1);
      expect(teks.last, 'beli makan kwetiau 17000 pakai BRI');
      expect(mesin.kaliCancel, 0);
    },
  );

  test('sesi tanpa hasil akhir tetap ditutup setelah menunggu', () async {
    await siapkan();
    await layanan.mulai(teks.add);

    mesin.ucapkan('beli makan kwetiau');
    mesin.tutupSesi();
    await Future<void>.delayed(
      SpeechService.tungguHasilAkhir + const Duration(milliseconds: 300),
    );

    expect(selesai, 1);
    // Ucapan sementara tetap dipakai, bukan dibuang.
    expect(teks.last, 'beli makan kwetiau');
  });

  test('sesi kedua berjalan setelah sesi pertama selesai', () async {
    await siapkan();

    await layanan.mulai(teks.add);
    mesin.ucapkan('jajan kopi 18000', akhir: true);
    await Future<void>.delayed(Duration.zero);

    await layanan.mulai(teks.add);
    final sebelum = teks.length;
    expect(sebelum, 1);
    mesin.ucapkan('beli bensin 50000', akhir: true);
    await Future<void>.delayed(Duration.zero);

    expect(mesin.kaliListen, 2);
    expect(selesai, 2);
    // Ucapan sesi pertama tidak boleh terbawa ke sesi kedua.
    expect(teks.skip(sebelum), ['beli bensin 50000']);
  });

  test(
    'mesin yang menolak diam-diam dibersihkan lalu diulang sekali',
    () async {
      await siapkan();
      mesin.tolakDiamKali = 1;

      await layanan.mulai(teks.add);

      // Percobaan pertama tidak menghasilkan status apa pun; sesi dibersihkan
      // lalu mikrofon dinyalakan lagi.
      expect(mesin.kaliListen, 2);
      expect(mesin.kaliCancel, 1);
      expect(galat, isEmpty);

      mesin.ucapkan('beli makan 20000', akhir: true);
      await Future<void>.delayed(Duration.zero);
      expect(teks.last, 'beli makan 20000');
    },
  );

  test('penolakan diam yang berulang dilaporkan, bukan didiamkan', () async {
    await siapkan();
    mesin.tolakDiamKali = 99;

    await layanan.mulai(teks.add);

    expect(mesin.kaliListen, 2);
    expect(galat.single, contains('Mikrofon masih dipakai'));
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

  test('Batal membuang sesi tanpa memicu selesai', () async {
    await siapkan();
    await layanan.mulai(teks.add);
    await layanan.batalkan();

    expect(mesin.kaliCancel, 1);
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

    // Android sering melapor `no_match`/`speech_timeout` setelah sebagian
    // ucapan dikenali; teksnya lebih berharga daripada kode galat.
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

    // Percobaan berikutnya harus bisa berjalan lagi.
    mesin.meledak = false;
    await layanan.mulai(teks.add);
    mesin.ucapkan('beli makan 15000', akhir: true);
    await Future<void>.delayed(Duration.zero);
    expect(selesai, 1);
  });
}
