import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/errors/failure.dart';
import '../../features/assistant/domain/chat_message.dart';
import 'ai_source.dart';

/// Mistake one source and decide whether another source is worth trying.
///
/// Separated from [AiFailure] because rotation needs to know the difference: rejected lock
/// will not change even if you try again, while the quota runs out or
/// The broken network may recover later.
class ErrorSourceAi implements Exception {
  const ErrorSourceAi(this.message, {required this.tryOther, this.pauseSecond});

  final String message;
  final bool tryOther;

  /// This source should be skipped for a long time. `null` means use default pause.
  final int? pauseSecond;
}

/// Sends one request to one AI source.
///
/// Only two forms of the request body are written, corresponding to the two forms of the API in
/// [ProviderAiInfo.useOpenAiForm].
class SenderAi {
  SenderAi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration _limitTime = Duration(seconds: 30);

  Future<String> send({
    required SourceAi sumber,
    required String kunci,
    required RequestAi request,
  }) async {
    // The final layer before hitting the network: stored sources can
    // comes from an old version of the app or edited preferences.
    final errorModel = sumber.provider.errorModel(sumber.model);
    if (errorModel != null) {
      throw ErrorSourceAi(errorModel, tryOther: true);
    }

    final badan = sumber.provider.useShapeOpenAi
        ? _badanOpenAi(sumber.model, request)
        : _badanGemini(request);

    late final http.Response response;
    try {
      response = await _client
          .post(
            sumber.provider.endpoint(sumber.model),
            headers: {
              'Content-Type': 'application/json',
              if (sumber.provider.useShapeOpenAi)
                'Authorization': 'Bearer $kunci'
              else
                'x-goog-api-key': kunci,
            },
            body: jsonEncode(badan),
          )
          .timeout(_limitTime);
    } on Exception {
      throw const ErrorSourceAi(
        'Tidak dapat menghubungi layanan AI. Periksa koneksi internet.',
        tryOther: true,
      );
    }

    if (response.statusCode != 200) {
      throw ErrorSourceAi(
        messageErrorAi(response.statusCode),
        // Wrong keys will not become correct by retrying, however
        // Other sources can still be used.
        tryOther: true,
        pauseSecond: response.statusCode == 429 ? 300 : null,
      );
    }

    final Object? results;
    try {
      results = jsonDecode(response.body);
    } on FormatException {
      throw ErrorSourceAi(
        'Tanggapan ${sumber.provider.nama} tidak dikenali.',
        tryOther: true,
      );
    }
    if (results is! Map<String, dynamic>) {
      throw ErrorSourceAi(
        'Tanggapan ${sumber.provider.nama} tidak dikenali.',
        tryOther: true,
      );
    }

    final text = sumber.provider.useShapeOpenAi
        ? _textOpenAi(results)
        : _textGemini(results);
    if (text.isEmpty) {
      throw ErrorSourceAi(
        '${sumber.provider.nama} tidak memberikan jawaban.',
        tryOther: true,
      );
    }
    return text;
  }

  Map<String, dynamic> _badanGemini(RequestAi p) => {
    'contents': [
      for (final message in p.history)
        {
          'role': message.role == RoleMessage.user ? 'user' : 'model',
          'parts': [
            {'text': message.text},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': p.prompt},
        ],
      },
    ],
    'generationConfig': {
      'temperature': p.temperature,
      'maxOutputTokens': p.maxToken,
    },
    if (p.systemInstruction != null)
      'systemInstruction': {
        'parts': [
          {'text': p.systemInstruction},
        ],
      },
  };

  Map<String, dynamic> _badanOpenAi(String model, RequestAi p) => {
    'model': model,
    'messages': [
      if (p.systemInstruction != null)
        {'role': 'system', 'content': p.systemInstruction},
      for (final message in p.history)
        {
          'role': message.role == RoleMessage.user ? 'user' : 'assistant',
          'content': message.text,
        },
      {'role': 'user', 'content': p.prompt},
    ],
    'temperature': p.temperature,
    'max_tokens': p.maxToken,
  };

  String _textGemini(Map<String, dynamic> response) {
    final candidate = response['candidates'];
    if (candidate is! List || candidate.isEmpty) return '';
    final isi = (candidate.first as Map)['content'];
    if (isi is! Map) return '';
    final part = isi['parts'];
    if (part is! List) return '';
    return part
        .whereType<Map>()
        .map((p) => p['text'])
        .whereType<String>()
        .join()
        .trim();
  }

  String _textOpenAi(Map<String, dynamic> response) {
    final option = response['choices'];
    if (option is! List || option.isEmpty) return '';
    final message = (option.first as Map)['message'];
    if (message is! Map) return '';
    final isi = message['content'];
    return isi is String ? isi.trim() : '';
  }
}
