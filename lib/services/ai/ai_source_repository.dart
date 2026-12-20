import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/crypto/key_manager.dart';
import '../../core/settings/settings_repository.dart';
import 'ai_source.dart';

/// List of AI sources and their keys.
///
/// Two storage areas, according to the nature of the data:
/// - **list** (provider, name, model, order) in database preferences — no
///   confidential, but **does not participate in backup**: register without lock on device
///   new only displays sources that cannot be used.
/// - **keys** in Android Keystore with name `ai_key_<id>_v1`, one per
///   source. Own namespace so that the AI key cannot delete the key
///   database or backup token.
class SourceAiRepository {
  SourceAiRepository({required this.settings, FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final SettingsRepository settings;
  final FlutterSecureStorage _storage;

  static const AndroidOptions _options = AndroidOptions(resetOnError: false);

  static String nameKey(String id) => 'ai_key_${id}_v1';

  static String _legacyNameKey(String id) => 'ai_kunci_${id}_v1';

  Future<List<SourceAi>> list() async =>
      SourceAi.listFromJson(await settings.sourceAi());

  Future<void> saveList(List<SourceAi> list) =>
      settings.setSourceAi(SourceAi.toJson(list));

  /// Add or replace a source; list order = trial order.
  Future<void> save(SourceAi source) async {
    final list = await this.list();
    final index = list.indexWhere((s) => s.id == source.id);
    if (index < 0) {
      await saveList([...list, source]);
    } else {
      final fresh = [...list]..[index] = source;
      await saveList(fresh);
    }
  }

  Future<void> delete(String id) async {
    final list = await this.list();
    await saveList([
      for (final s in list)
        if (s.id != id) s,
    ]);
    await deleteKey(id);
  }

  Future<String?> key(String id) async {
    var value = await _storage.read(key: nameKey(id), aOptions: _options);
    if (value == null || value.trim().isEmpty) {
      final legacy = await _storage.read(
        key: _legacyNameKey(id),
        aOptions: _options,
      );
      if (legacy == null || legacy.trim().isEmpty) return null;
      value = legacy.trim();
      await _storage.write(key: nameKey(id), value: value, aOptions: _options);
      await _deleteLegacyKey(id);
    }
    return value.trim();
  }

  Future<void> saveKey(String id, String key) async {
    await _storage.write(
      key: nameKey(id),
      value: key.trim(),
      aOptions: _options,
    );
    await _deleteLegacyKey(id);
  }

  Future<void> deleteKey(String id) async {
    await _storage.delete(key: nameKey(id), aOptions: _options);
    await _deleteLegacyKey(id);
  }

  Future<void> _deleteLegacyKey(String id) async {
    try {
      await _storage.delete(key: _legacyNameKey(id), aOptions: _options);
    } on Object {
      // The current key is already written or deleted.
    }
  }

  /// Active sources that have keys, in order of storage.
  Future<List<SourceAi>> readyUse() async {
    final results = <SourceAi>[];
    for (final s in await list()) {
      if (!s.active) continue;
      if (await key(s.id) == null) continue;
      results.add(s);
    }
    return results;
  }

  /// Moved a single Google key from the previous version to the source list.
  ///
  /// Before crowdsourcing, apps stored one Google key in
  /// [SafeKey.Aikey]. The key **cannot be lost quietly**: ia
  /// moved to source `Google AI` then deleted from old place, so
  /// can still be viewed, tested, and deleted by the owner. If the user already has
  /// Google's own source, the old key remains stored as a separate source —
  /// overwriting or discarding other people's keys is not the application's right.
  ///
  /// Safe is called many times: after the old key is removed, call
  /// the next one does nothing.
  Future<void> migrateLegacyKey() async {
    final previous = await _storage.read(key: SecureKeys.keyAi);
    final key = previous?.trim();
    if (key == null || key.isEmpty) return;

    final list = await this.list();
    final alreadyAvailableGoogle = list.any(
      (s) => s.provider == ProviderAi.google,
    );
    final source = SourceAi(
      id: 'ai-lama-${DateTime.now().microsecondsSinceEpoch}',
      provider: ProviderAi.google,
      label: alreadyAvailableGoogle
          ? 'Google AI (dari versi lama)'
          : 'Google AI',
      model: ProviderAi.google.exampleModel,
    );

    await saveKey(source.id, key);
    await saveList([...list, source]);
    await _storage.delete(key: SecureKeys.keyAi);
  }
}
