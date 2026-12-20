import 'dart:convert';

import '../../features/assistant/domain/chat_message.dart';

/// Supported AI providers.
///
/// There are only two forms of requests that need to be written: Google has REST
/// itself, while Groq, OpenRouter, and DeepSeek all use forms
/// `chat/completions` belongs to OpenAI. Therefore four providers are sufficient to handle
/// two senders — not four implementations with nearly the same content.
enum ProviderAi { google, groq, openRouter, deepSeek }

extension ProviderAiInfo on ProviderAi {
  /// Values stored in preferences. Do not change: old values ​​will be lost.
  String get code => switch (this) {
    ProviderAi.google => 'google',
    ProviderAi.groq => 'groq',
    ProviderAi.openRouter => 'openrouter',
    ProviderAi.deepSeek => 'deepseek',
  };

  String get name => switch (this) {
    ProviderAi.google => 'Google AI',
    ProviderAi.groq => 'Groq',
    ProviderAi.openRouter => 'OpenRouter',
    ProviderAi.deepSeek => 'DeepSeek',
  };

  bool get useShapeOpenAi => this != ProviderAi.google;

  /// Examples of commonly used model names.
  ///
  /// This is an **example**, not a benchmark: model names change quite often, and
  /// user may type another name. Don't lock the list here.
  String get exampleModel => switch (this) {
    ProviderAi.google => 'gemini-3.5-flash-lite',
    ProviderAi.groq => 'llama-3.3-70b-versatile',
    ProviderAi.openRouter => 'meta-llama/llama-3.3-70b-instruct:free',
    ProviderAi.deepSeek => 'deepseek-chat',
  };

  /// Where the key is created.
  String get addressKey => switch (this) {
    ProviderAi.google => 'aistudio.google.com/apikey',
    ProviderAi.groq => 'console.groq.com/keys',
    ProviderAi.openRouter => 'openrouter.ai/keys',
    ProviderAi.deepSeek => 'platform.deepseek.com/api_keys',
  };

  /// One honest sentence about where the data goes.
  String get notePrivacy => switch (this) {
    ProviderAi.google =>
      'Ringkasan keuangan Anda dikirim ke Google setiap kali bertanya.',
    ProviderAi.groq =>
      'Ringkasan keuangan Anda dikirim ke Groq setiap bertanya.',
    ProviderAi.openRouter =>
      'Ringkasan keuangan Anda dikirim ke OpenRouter dan penerus model yang '
          'dipilih di sana.',
    ProviderAi.deepSeek =>
      'Ringkasan keuangan Anda dikirim ke DeepSeek setiap bertanya.',
  };

  /// The reason the model name should not be used, or `null` if reasonable.
  ///
  /// The model name is typed by the user and (for Google) goes into the URL path.
  /// Therefore the form is restricted: no `/`, no `..`, and no spaces —
  /// so that there is no way to write the name that moves the request address.
  String? errorModel(String model) {
    final name = model.trim();
    if (name.isEmpty) return 'Nama model belum diisi.';
    if (name.contains('..')) return 'Nama model tidak boleh berisi "..".';
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:/-]*$').hasMatch(name)) {
      return 'Nama model hanya boleh huruf, angka, titik, garis miring, '
          'garis bawah, dan titik dua.';
    }
    if (!useShapeOpenAi && name.contains('/')) {
      return 'Nama model ${this.name} tidak boleh berisi "/".';
    }
    return null;
  }

  Uri endpoint(String model) => switch (this) {
    ProviderAi.google => Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      // Encoding as second layer: [errorModel] has rejected strange names.
      '${Uri.encodeComponent(model)}:generateContent',
    ),
    ProviderAi.groq => Uri.parse(
      'https://api.groq.com/openai/v1/chat/completions',
    ),
    ProviderAi.openRouter => Uri.parse(
      'https://openrouter.ai/api/v1/chat/completions',
    ),
    ProviderAi.deepSeek => Uri.parse(
      'https://api.deepseek.com/v1/chat/completions',
    ),
  };

  static ProviderAi? fromCode(String code) {
    for (final p in ProviderAi.values) {
      if (p.code == code) return p;
    }
    return null;
  }
}

/// One user-saved AI source.
///
/// The key **isn't** here: the secret value lives in the Android Keystore
/// with key `ai_key_<id>_v1`. This object only contains things that are allowed
/// read by anyone who opens preferences.
class SourceAi {
  const SourceAi({
    required this.id,
    required this.provider,
    required this.label,
    required this.model,
    this.active = true,
  });

  final String id;
  final ProviderAi provider;

  /// The name the user sees, e.g. "Groq free" or "Google backup".
  final String label;
  final String model;
  final bool active;

  SourceAi copy({String? label, String? model, bool? active}) => SourceAi(
    id: id,
    provider: provider,
    label: label ?? this.label,
    model: model ?? this.model,
    active: active ?? this.active,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'provider': provider.code,
    'label': label,
    'model': model,
    'active': active,
  };

  /// `null` if one of the critical parts is not recognized — the source is corrupt
  /// skipped, rather than making the entire list fail to read.
  static SourceAi? fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final code = map['provider'];
    final label = map['label'];
    final model = map['model'];
    if (id is! String || code is! String || model is! String) return null;
    final provider = ProviderAiInfo.fromCode(code);
    if (provider == null) return null;
    return SourceAi(
      id: id,
      provider: provider,
      label: label is String && label.trim().isNotEmpty
          ? label.trim()
          : provider.name,
      model: model.trim(),
      active: map['active'] is bool ? map['active'] as bool : true,
    );
  }

  static List<SourceAi> listFromJson(String? json) {
    if (json == null || json.trim().isEmpty) return const [];
    final Object? content;
    try {
      content = jsonDecode(json);
    } on FormatException {
      return const [];
    }
    if (content is! List) return const [];

    return [
      for (final row in content)
        if (row is Map<String, dynamic>) ?SourceAi.fromMap(row),
    ];
  }

  /// Shapes are saved in preferences.
  static String toJson(List<SourceAi> list) =>
      jsonEncode([for (final s in list) s.toMap()]);
}

/// One answer along with the source that produced it.
class AnswerAi {
  const AnswerAi({required this.text, required this.source});

  final String text;

  /// `null` if the answer comes from the old Google key (single path).
  final SourceAi? source;
}

/// Indonesian error message for HTTP status code.
String messageErrorAi(int status) => switch (status) {
  400 => 'Permintaan ditolak penyedia AI. Coba ubah pertanyaan Anda.',
  401 || 403 => 'Kunci API ditolak. Periksa kembali kuncinya.',
  404 => 'Model tidak tersedia untuk kunci ini.',
  429 => 'Kuota AI habis. Coba lagi nanti atau pakai sumber lain.',
  >= 500 => 'Layanan AI sedang bermasalah. Coba lagi.',
  _ => 'Permintaan gagal ($status). Coba lagi.',
};

/// Message sent to the model: one short request.
class RequestAi {
  const RequestAi({
    required this.prompt,
    this.history = const [],
    this.systemInstruction,
    this.temperature = 0.4,
    this.maxToken = 1024,
  });

  final String prompt;
  final List<ChatMessage> history;
  final String? systemInstruction;
  final double temperature;
  final int maxToken;
}
