import 'package:speech_to_text/speech_to_text.dart';

/// Pembungkus `speech_to_text` dengan locale Indonesia.
class SpeechService {
  SpeechService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _siap = false;

  /// Dipanggil sekali ketika mesin pengenal suara selesai — baik karena
  /// pengguna berhenti bicara, batas waktu tercapai, maupun karena dihentikan.
  void Function()? _saatSelesai;

  Future<bool> siapkan({void Function()? saatSelesai}) async {
    _saatSelesai = saatSelesai;
    if (_siap) return true;

    _siap = await _speech.initialize(
      onStatus: (status) {
        // `done` = semua hasil sudah dikirim, `notListening` = berhenti
        // mendengarkan. Keduanya menandakan rekaman selesai.
        if (status == 'done' || status == 'notListening') {
          _saatSelesai?.call();
        }
      },
    );
    return _siap;
  }

  bool get sedangMendengar => _speech.isListening;

  Future<void> mulai(void Function(String) onHasil) async {
    await _speech.listen(
      onResult: (hasil) => onHasil(hasil.recognizedWords),
      listenOptions: SpeechListenOptions(
        localeId: 'id_ID',
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> berhenti() => _speech.stop();
}
