import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ai/gemini_service.dart';

/// Layanan AI dipakai bersama oleh Pengaturan dan Asisten.
final geminiServiceProvider = Provider<GeminiService>((ref) => GeminiService());

/// Kunci API yang tersimpan. `null` berarti belum diatur.
final kunciAiProvider = FutureProvider<String?>((ref) {
  return ref.watch(geminiServiceProvider).bacaKunci();
});
