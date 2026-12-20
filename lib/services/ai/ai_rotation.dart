import 'dart:async';

import '../../core/errors/failure.dart';
import 'ai_sender.dart';
import 'ai_source.dart';
import 'ai_source_repository.dart';

/// One source is being skipped because it just failed.
class _Pause {
  const _Pause(this.until);

  final DateTime until;
}

/// Send questions to AI sources in order, moving on if they fail.
///
/// Two rules determine its shape:
/// - **List order = trial order.** Users can set their own
///   which comes first.
/// - **New sources fail briefly skipped**, not tried every time
///   message. Without pause, one key whose quota is exhausted will slow down each
///   questions afterwards.
///
/// There is only one path: the source list. No more single Google key
/// separately — Google is one of the providers on the list, as is
/// other.
class RotationAi {
  RotationAi({
    required this.source,
    required this.sender,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final SourceAiRepository source;
  final SenderAi sender;
  final DateTime Function() _now;

  final Map<String, _Pause> _pause = {};

  /// `true` if there is at least one source that can be used.
  Future<bool> availableReady() async => (await source.readyUse()).isNotEmpty;

  Future<AnswerAi> ask({required RequestAi request}) async {
    final list = await source.readyUse();
    if (list.isEmpty) {
      throw const AiFailure(
        'Belum ada sumber AI yang bisa dipakai. Tambahkan kuncinya di '
        'Pengaturan → Sumber AI.',
      );
    }

    final messageError = <String>[];
    final time = _now();

    for (final candidate in list) {
      final pause = _pause[candidate.id];
      if (pause != null && pause.until.isAfter(time)) continue;

      final key = await source.key(candidate.id);
      if (key == null) continue;

      try {
        final text = await sender.send(
          source: candidate,
          key: key,
          request: request,
        );
        _pause.remove(candidate.id);
        return AnswerAi(text: text, source: candidate);
      } on ErrorSourceAi catch (error) {
        _pause[candidate.id] = _Pause(
          time.add(Duration(seconds: error.pauseSecond ?? 60)),
        );
        messageError.add('${candidate.label}: ${error.message}');
        if (!error.tryOther) break;
      }
    }

    if (messageError.isEmpty) {
      throw const AiFailure(
        'Semua sumber AI sedang jeda setelah gagal. Coba lagi beberapa saat.',
      );
    }
    // The first message is the most useful for the user; the rest explains
    // that other sources are also tried — don't hide it.
    throw AiFailure(
      messageError.length == 1
          ? messageError.first
          : '${messageError.first}\n\nSumber lain juga dicoba: '
                '${messageError.skip(1).join(' · ')}',
    );
  }

  /// Test a single source without changing the order or pausing.
  Future<void> uji(SourceAi source, String key) async {
    await sender.send(
      source: source,
      key: key,
      request: const RequestAi(
        prompt: 'Balas dengan satu kata: siap.',
        maxToken: 16,
      ),
    );
  }
}
