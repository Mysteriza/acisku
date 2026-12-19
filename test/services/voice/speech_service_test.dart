import 'package:acisku/services/voice/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Fake recognition engine that mimics the plugin's **native** behavior:
///
/// - `startListening` silently reject (no error, no state) if flag
///   `listening` is still `true` — this is why the second session may never start.
/// - `notifyListening(true)` is only sent when the flag changes.
/// - `cancel()` and `stop()` both cleared that flag.
class _SpeechFake extends SpeechToText {
  _SpeechFake() : super.withMethodChannel();

  void Function(String)? _status;
  void Function(SpeechRecognitionError)? _error;
  void Function(SpeechRecognitionResult)? _candidate;

  int kaliListen = 0;
  int kaliStop = 0;
  int kaliCancel = 0;
  int kaliLocales = 0;

  /// Emulates the plugin's `listening` flag.
  bool hear = false;

  /// If true, the identifier rejects all new sessions.
  bool refuseAlways = false;

  /// If true, `listen` throws.
  bool explode = false;

  /// Pause before `listening` status is sent, to emulate a slow channel.
  Duration postponeStatus = Duration.zero;

  SpeechListenOptions? optionsLast;

  /// The same as the plugin's `isListening`: follows native flags.
  @override
  bool get isListening => hear;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    debugLogging = false,
    Duration finalTimeout = const Duration(seconds: 2),
    List<SpeechConfigOption>? options,
  }) async {
    _error = onError;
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
    optionsLast = listenOptions;
    if (explode) throw Exception('mic rusak');
    if (refuseAlways) return;
    // Native refuses without a word if the flag is still on.
    if (hear) return;
    hear = true;
    _candidate = onResult;
    if (postponeStatus == Duration.zero) {
      _status?.call('listening');
    } else {
      Future<void>.delayed(postponeStatus, () => _status?.call('listening'));
    }
  }

  @override
  Future<void> stop() async {
    kaliStop++;
    if (!hear) return;
    say('ucapan terakhir', end: true);
    closeSession();
  }

  @override
  Future<void> cancel() async {
    kaliCancel++;
    _candidate = null;
    if (!hear) return;
    hear = false;
    _status?.call('notListening');
    _status?.call('done');
  }

  @override
  Future<List<LocaleName>> locales() async {
    kaliLocales++;
    return [LocaleName('en_US', 'English (United States)')];
  }

  void say(String text, {bool end = false}) => _candidate?.call(
    SpeechRecognitionResult([
      SpeechRecognitionWords(text, null, 1),
    ], (end ? ResultType.finalResult : ResultType.partial).value),
  );

  void closeSession() {
    if (!hear) return;
    hear = false;
    _status?.call('notListening');
    _status?.call('done');
  }

  void sendError(String message, {bool permanent = false}) =>
      _error?.call(SpeechRecognitionError(message, permanent));
}

void main() {
  late _SpeechFake machine;
  late SpeechService service;
  late int done;
  late List<String> error;
  late List<String> text;

  setUp(() {
    machine = _SpeechFake();
    service = SpeechService(speech: machine);
    done = 0;
    error = [];
    text = [];
  });

  Future<void> prepare() =>
      service.prepare(momentDone: () => done++, momentError: error.add);

  test(
    'bahasa Indonesia dipatok, bukan diambil dari daftar perangkat',
    () async {
      await prepare();
      await service.start(text.add);

      expect(machine.optionsLast?.localeId, 'id_ID');
      expect(machine.kaliLocales, 0);
    },
  );

  test('merekam memakai batas 30 detik dan jeda diam 2 detik', () async {
    await prepare();
    await service.start(text.add);

    expect(machine.optionsLast?.listenFor, const Duration(seconds: 30));
    expect(machine.optionsLast?.pauseFor, const Duration(seconds: 2));
    expect(machine.optionsLast?.partialResults, isTrue);
  });

  test(
    'sesi yang tertinggal dilepas dulu, sehingga percobaan kedua tetap mulai',
    () async {
      await prepare();

      // The real situation that used to cause the second session to be rejected without news: the flag
      // native is still on even though the Dart side thinks the session is complete.
      machine.hear = true;

      await service.start(text.add);

      expect(machine.kaliCancel, greaterThanOrEqualTo(1));
      expect(machine.kaliListen, 1, reason: 'tidak perlu mengulang');
      expect(error, isEmpty);

      machine.say('beli makan ayam 17000', end: true);
      await Future<void>.delayed(Duration.zero);
      expect(text.last, 'beli makan ayam 17000');
    },
  );

  test('hasil akhir menutup sesi tanpa membatalkan', () async {
    await prepare();
    await service.start(text.add);

    machine.say('beli makan ayam 17000', end: true);
    await Future<void>.delayed(Duration.zero);

    expect(machine.kaliStop, 1);
    expect(done, 1);
  });

  test('hasil sementara tidak menutup sesi lebih awal', () async {
    await prepare();
    await service.start(text.add);

    machine.say('beli makan');
    await Future<void>.delayed(Duration.zero);

    expect(done, 0);
  });

  test('notListening menunggu hasil akhir, bukan langsung membuang', () async {
    await prepare();
    await service.start(text.add);

    machine.say('beli makan kwetiau 17000');
    machine.closeSession();
    machine.say('beli makan kwetiau 17000 pakai BRI', end: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(done, 1);
    expect(text.last, 'beli makan kwetiau 17000 pakai BRI');
  });

  test('sesi tanpa hasil akhir tetap ditutup setelah menunggu', () async {
    await prepare();
    await service.start(text.add);

    machine.say('beli makan kwetiau');
    machine.closeSession();
    await Future<void>.delayed(
      SpeechService.waitResultsEnd + const Duration(milliseconds: 300),
    );

    expect(done, 1);
    expect(text.last, 'beli makan kwetiau');
  });

  test('dua sesi berurutan sama-sama berjalan', () async {
    await prepare();

    await service.start(text.add);
    machine.say('jajan kopi 18000', end: true);
    await Future<void>.delayed(Duration.zero);

    await service.start(text.add);
    machine.say('beli bensin 50000', end: true);
    await Future<void>.delayed(Duration.zero);

    expect(machine.kaliListen, 2);
    expect(done, 2);
    expect(text.last, 'beli bensin 50000');
    expect(error, isEmpty);
  });

  test('status listening yang terlambat tidak membuang sesi', () async {
    await prepare();
    machine.postponeStatus = const Duration(milliseconds: 300);

    await service.start(text.add);

    expect(machine.kaliListen, 1);
    expect(error, isEmpty);

    machine.say('beli makan 17000', end: true);
    await Future<void>.delayed(Duration.zero);
    expect(text.last, 'beli makan 17000');
  });

  test('pengenal yang menolak terus dilaporkan dengan pesan jujur', () async {
    await prepare();
    machine.refuseAlways = true;

    await service.start(text.add);

    expect(machine.kaliListen, 2, reason: 'satu percobaan ulang');
    expect(error.single, contains('Mikrofon belum bisa dipakai'));
    expect(error.single, isNot(contains('aplikasi lain')));
  });

  test('menekan tombol lagi memakai stop dan memakai hasil akhirnya', () async {
    await prepare();
    await service.start(text.add);
    await service.stop();
    await Future<void>.delayed(Duration.zero);

    expect(machine.kaliStop, 1);
    expect(text.last, 'ucapan terakhir');
    expect(done, 1);
  });
  test('Batal melepas mikrofon tanpa memicu selesai', () async {
    await prepare();
    await service.start(text.add);
    await service.cancel();

    expect(machine.kaliCancel, greaterThanOrEqualTo(1));
    expect(machine.hear, isFalse);
    expect(done, 0);
  });

  test('galat tanpa ucapan tampil sebagai pesan Indonesia', () async {
    await prepare();
    await service.start(text.add);
    machine.sendError('error_network');
    await Future<void>.delayed(Duration.zero);

    expect(error.single, contains('koneksi'));
  });

  test('galat diabaikan bila ucapan sudah terbaca', () async {
    await prepare();
    await service.start(text.add);

    machine.say('beli makan ayam 17000');
    machine.sendError('error_no_match');
    await Future<void>.delayed(Duration.zero);

    expect(error, isEmpty);
    expect(done, 1);
    expect(text.last, 'beli makan ayam 17000');
  });

  test('galat bahasa menunjuk ke pengaturan paket bahasa', () async {
    await prepare();
    await service.start(text.add);
    machine.sendError('error_language_unavailable');
    await Future<void>.delayed(Duration.zero);

    expect(error.single, contains('paket bahasanya'));
  });

  test('mulai menyiapkan ulang sendiri bila belum siap', () async {
    await service.start(text.add);

    expect(machine.kaliListen, 1);
    expect(error, isEmpty);
  });

  test('mesin yang melempar galat melapor tanpa menggantung', () async {
    await prepare();
    machine.explode = true;
    await service.start(text.add);

    expect(error.single, contains('tidak bisa dimulai'));

    machine.explode = false;
    await service.start(text.add);
    machine.say('beli makan 15000', end: true);
    await Future<void>.delayed(Duration.zero);
    expect(done, 1);
  });
}
