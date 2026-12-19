import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/debug/log_debug.dart';

/// Sound engine interface, so that sound sheets can be tested without a microphone.
abstract class MachineSound {
  /// Setting up the machine and installing the listener.
  Future<bool> prepare({
    required void Function() momentDone,
    void Function(String message)? momentError,
  });

  /// Start a recording session.
  Future<void> start(void Function(String) onResults);

  /// Stop the session early and use the final results.
  Future<void> stop();

  /// Discard the running session. Mandatory when the sheet is closed.
  Future<void> cancel();
}

/// `speech_to_text` wrapper in Indonesian.
///
/// Lessons from the Android plugin source that defines the form of this class:
///
/// - `startListening` **reject silently** (`result.success(false)`, no error
///   and no status) if the `listening` flag on the native side is still `true`. Flags
///   it's only resent when it's different, so a new session may never occur
///   given the status `listening`.
/// - The only way to clear that flag is `stop()`/`cancel()`.
///   Therefore, the start of each session is preceded by `cancel()` which is cheap and idempotent.
/// - `cancel()` discards the final result and disconnects the identifier, so
///   Normal session closure uses `stop()`.
class SpeechService implements MachineSound {
  SpeechService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  /// One machine for the entire application: `initialize()` just once, and status
  /// from the plugin does not change owner when the sheet is reopened.
  static final SpeechService together = SpeechService();

  final SpeechToText _speech;

  /// Pegged, don't take it from `locales()`: on Android 13+ that list only
  /// loading the on-device language and its backup targets non-identifying packages
  /// on a Samsung cellphone, so that Indonesian speech is recognized as English.
  static const String language = 'id_ID';
  static const String labelLanguage = 'Indonesia';

  /// Limit one recording session.
  static const Duration limitListen = Duration(seconds: 30);

  /// Silent pause that closes the session — owner request: 2 seconds.
  static const Duration _pauseDone = Duration(seconds: 2);

  /// The limit waits for the final result after the recognizer stops listening.
  static const Duration waitResultsEnd = Duration(milliseconds: 600);

  /// Limit waiting for the first sign of life after `listen`.
  static const Duration _waitStart = Duration(milliseconds: 900);

  /// Pause for the native identifier to completely release the microphone.
  static const Duration _pauseRelease = Duration(milliseconds: 200);

  /// The only text for "voice machine cannot be used", is used sheet
  /// voice and path `mulai` so that there are no two different sentences.
  static const String messageNotReady =
      'Pengenalan suara HP tidak aktif. Buka Setelan → Bahasa & masukan → '
      'Input suara, aktifkan layanannya, lalu buka lembar ini lagi.';

  bool _ready = false;
  bool _sessionActive = false;
  bool _cancelling = false;
  bool _hear = false;
  bool _endReceived = false;
  bool _sedangStop = false;
  String _textLast = '';

  Timer? _closing;
  Completer<bool>? _kabar;

  void Function()? _momentDone;
  void Function(String message)? _momentError;

  @override
  Future<bool> prepare({
    required void Function() momentDone,
    void Function(String message)? momentError,
  }) async {
    _momentDone = momentDone;
    _momentError = momentError;
    if (_ready) return true;
    return _initialization();
  }

  Future<bool> _initialization() async {
    try {
      _ready = await _speech.initialize(
        onStatus: _receiveStatus,
        onError: _receiveError,
      );
    } on Object catch (error) {
      LogDebug.instance.error('Input suara: initialize gagal', error);
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<void> start(void Function(String) onResults) async {
    if (!_ready && !await _initialization()) {
      _momentError?.call(messageNotReady);
      return;
    }

    _cancelling = false;
    _textLast = '';
    _endReceived = false;

    // The rest of the previous session is finished first. Without this native identifier
    // still thinks he's listening and rejects a new session without a word.
    await _release();

    if (await _listen(onResults)) return;

    LogDebug.instance.warning(
      'Input suara: pengenal diam, mencoba bangunkan ulang.',
    );
    await _release();

    if (await _listen(onResults)) return;

    _sessionActive = false;
    LogDebug.instance.error('Input suara: pengenal menolak sesi baru.');
    _momentError?.call(
      'Mikrofon belum bisa dipakai. Tutup lembar ini, lalu buka lagi.',
    );
  }

  /// Removes the microphone from any session.
  ///
  /// `cancel()` is used because it is the only call that clears the flag
  /// `listening` native, and safe to call when there is no session (native only
  /// answered `false`).
  Future<void> _release() async {
    _closing?.cancel();
    _closing = null;
    _sessionActive = false;
    _hear = false;
    _sedangStop = false;
    try {
      await _speech.cancel();
    } on Object {
      // No sessions need to be removed.
    }
    await Future<void>.delayed(_pauseRelease);
  }

  /// One attempt turned on the microphone.
  ///
  /// `false` means there is no sign of life at all from the identifier.
  Future<bool> _listen(void Function(String) onResults) async {
    _hear = false;
    _sessionActive = true;
    final kabar = Completer<bool>();
    _kabar = kabar;

    try {
      await _speech.listen(
        onResult: (results) => _receiveResults(results, onResults),
        listenOptions: SpeechListenOptions(
          localeId: language,
          listenFor: limitListen,
          pauseFor: _pauseDone,
          partialResults: true,
        ),
      );
    } on Object catch (error) {
      _kabar = null;
      _sessionActive = false;
      LogDebug.instance.error('Input suara: listen ditolak', error);
      _momentError?.call('Rekaman tidak bisa dimulai. Coba lagi.');
      return true;
    }

    // Status and results come through separate channels, so they cannot be read from
    // return value `listen`. Give it time, don't jump to conclusions too quickly.
    final live =
        _hear || await kabar.future.timeout(_waitStart, onTimeout: () => false);
    _kabar = null;

    if (!live) {
      _sessionActive = false;
      LogDebug.instance.info(
        'Input suara: tidak ada kabar dari pengenal '
        '(isListening=${_speech.isListening}, '
        'status=${_speech.lastStatus.isEmpty ? '-' : _speech.lastStatus}).',
      );
      return false;
    }
    LogDebug.instance.info('Input suara: mikrofon menyala.');
    return true;
  }

  void _signLive() {
    final kabar = _kabar;
    if (kabar != null && !kabar.isCompleted) kabar.complete(true);
  }

  void _receiveResults(
    SpeechRecognitionResult results,
    void Function(String) onResults,
  ) {
    // Results that arrive after the session is closed must not overwrite the entries
    // has been sent to the form.
    if (!_sessionActive) return;
    _signLive();
    final text = results.recognizedWords.trim();
    if (text.isNotEmpty) {
      _textLast = text;
      onResults(text);
    }
    if (results.finalResult) {
      _endReceived = true;
      // Full greeting: close now so the form can be filled in straight away.
      unawaited(_finish());
    }
  }

  @override
  Future<void> stop() async {
    if (!_sessionActive) return;
    // The introducer has been asked to stop; `_selesaikan` no need to ask again.
    _sedangStop = true;
    try {
      await _speech.stop();
    } on Object {
      await _finish();
      return;
    }
    _scheduleitClose();
  }

  @override
  Future<void> cancel() async {
    _cancelling = true;
    // Always released, even though the session is considered finished: Dart side belief
    // can be different from the native flag, and that's what makes the next session
    // rejected without warning.
    await _release();
  }

  void _receiveStatus(String status) {
    _signLive();
    final hear = status == 'listening';
    if (_hear != hear) {
      _hear = hear;
      LogDebug.instance.info('Input suara: status $status.');
    }

    if (status == 'done') {
      if (_endReceived) {
        unawaited(_finish());
      } else {
        _scheduleitClose();
      }
      return;
    }
    if (status == 'notListening') {
      _scheduleitClose();
    }
  }

  void _scheduleitClose() {
    if (!_sessionActive || _closing != null) return;
    _closing = Timer(waitResultsEnd, () => unawaited(_finish()));
  }

  /// Close the session just once, then notify the caller.
  ///
  /// `stop()` is used if the identifier is still listening (so the final result
  /// come); `cancel()` is used otherwise, to ensure native flags
  /// completely clean before the next session.
  Future<void> _finish() async {
    _closing?.cancel();
    _closing = null;
    if (!_sessionActive) return;
    _sessionActive = false;

    final cancel = _cancelling;
    _cancelling = false;
    final alreadyStop = _sedangStop;
    _sedangStop = false;

    if (!alreadyStop) {
      try {
        if (_speech.isListening) {
          await _speech.stop();
        } else {
          await _speech.cancel();
        }
      } on Object {
        // The session has indeed ended.
      }
    }

    if (cancel) return;
    LogDebug.instance.info(
      'Input suara: sesi ditutup, ${_textLast.length} karakter dikenali.',
    );
    _momentDone?.call();
  }

  void _receiveError(SpeechRecognitionError error) {
    _signLive();
    final availableText = _textLast.isNotEmpty;
    unawaited(_finish());
    if (availableText) {
      LogDebug.instance.info(
        'Input suara: galat ${error.errorMsg} diabaikan, ucapan sudah terbaca.',
      );
      return;
    }
    LogDebug.instance.warning('Input suara: galat ${error.errorMsg}.');
    _momentError?.call(_messageError(error));
  }

  /// Indonesian language messages for voice machine errors.
  ///
  /// Messages should not accuse other applications: `ERROR_RECOGNIZER_BUSY` as well
  /// appears when our own session has not yet finished.
  static String _messageError(SpeechRecognitionError error) {
    final code = error.errorMsg.toLowerCase();
    if (code.contains('network')) {
      return 'Perekam suara butuh koneksi untuk mengenali ucapan.';
    }
    if (code.contains('permission') || code.contains('not_allowed')) {
      return 'Izin mikrofon belum diberikan. Aktifkan di Pengaturan.';
    }
    if (code.contains('busy')) {
      return 'Mikrofon belum siap. Tunggu sebentar lalu coba lagi.';
    }
    if (code.contains('no_match') || code.contains('speech_timeout')) {
      return 'Ucapan tidak terdengar jelas. Coba ulangi lebih dekat.';
    }
    if (code.contains('language')) {
      return 'Bahasa Indonesia belum terpasang di pengenalan suara HP. '
          'Unduh paket bahasanya lewat tombol pengaturan di atas.';
    }
    return 'Rekaman gagal. Coba lagi.';
  }
}
