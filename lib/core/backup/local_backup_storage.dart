import 'package:flutter/services.dart';

import '../errors/failure.dart';

/// One backup file found inside the chosen local folder.
class LocalBackupFile {
  const LocalBackupFile({
    required this.id,
    required this.name,
    required this.modified,
    this.size,
  });

  /// Document URI used to read or delete the file.
  final String id;
  final String name;
  final DateTime modified;
  final int? size;
}

/// Storage access used by local backup, behind an interface so tests can use
/// an in-memory fake without an Android folder picker.
abstract class LocalBackupStorage {
  /// Opens the system folder picker and returns the persisted tree URI.
  Future<String?> pickFolder();

  /// Display name of the currently configured folder, if readable.
  Future<String?> folderName(String uri);

  /// Writes [content] as a new backup file inside [folderUri].
  Future<String> write({
    required String folderUri,
    required String fileName,
    required String content,
  });

  Future<List<LocalBackupFile>> list(String folderUri);
  Future<String> read(String fileUri);
  Future<void> delete(String fileUri);
}

/// Android Storage Access Framework implementation backed by MainActivity.
///
/// The user picks a folder once through the system picker; Acisku only gets
/// scoped access to that tree and never needs broad storage permission.
class MethodChannelLocalBackupStorage implements LocalBackupStorage {
  MethodChannelLocalBackupStorage([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel('acisku/local_backup');

  final MethodChannel _channel;

  @override
  Future<String?> pickFolder() async {
    try {
      return await _channel.invokeMethod<String>('pickFolder');
    } on PlatformException catch (e) {
      throw LocalBackupFailure(
        e.message ?? 'Folder cadangan lokal tidak bisa dipilih.',
      );
    }
  }

  @override
  Future<String?> folderName(String uri) async {
    try {
      return await _channel.invokeMethod<String>('folderName', {'uri': uri});
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<String> write({
    required String folderUri,
    required String fileName,
    required String content,
  }) async {
    try {
      final id = await _channel.invokeMethod<String>('writeBackup', {
        'uri': folderUri,
        'fileName': fileName,
        'content': content,
      });
      if (id == null || id.isEmpty) {
        throw const LocalBackupFailure(
          'Cadangan lokal gagal disimpan. Pilih ulang folder cadangan.',
          permanent: true,
        );
      }
      return id;
    } on PlatformException {
      throw const LocalBackupFailure(
        'Cadangan lokal gagal disimpan. Pilih ulang folder cadangan.',
        permanent: true,
      );
    }
  }

  @override
  Future<List<LocalBackupFile>> list(String folderUri) async {
    try {
      final raw = await _channel.invokeListMethod<Object?>('listBackups', {
        'uri': folderUri,
      });
      return [
        for (final item in raw ?? const <Object?>[])
          if (item is Map)
            LocalBackupFile(
              id: item['id'] as String,
              name: item['name'] as String,
              modified: DateTime.fromMillisecondsSinceEpoch(
                (item['modified'] as num?)?.toInt() ?? 0,
              ),
              size: (item['size'] as num?)?.toInt(),
            ),
      ];
    } on PlatformException {
      throw const LocalBackupFailure(
        'Folder cadangan lokal tidak bisa dibaca.',
      );
    }
  }

  @override
  Future<String> read(String fileUri) async {
    try {
      final content = await _channel.invokeMethod<String>('readBackup', {
        'uri': fileUri,
      });
      if (content == null) {
        throw const LocalBackupFailure(
          'Berkas cadangan lokal tidak bisa dibaca.',
        );
      }
      return content;
    } on PlatformException {
      throw const LocalBackupFailure(
        'Berkas cadangan lokal tidak bisa dibaca.',
      );
    }
  }

  @override
  Future<void> delete(String fileUri) async {
    try {
      await _channel.invokeMethod<bool>('deleteBackup', {'uri': fileUri});
    } on PlatformException {
      throw const LocalBackupFailure(
        'Berkas cadangan lama tidak bisa dihapus.',
      );
    }
  }
}
