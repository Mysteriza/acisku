import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../errors/failure.dart';

/// Backup server base address.
///
/// Empty by default: public repos do not carry private server addresses.
/// Fill in via `--dart-define=ACISKU_BACKUP_URL=https://...` during build.
const String urlServerBackup = String.fromEnvironment('ACISKU_BACKUP_URL');

/// The timeout of each request to the backup server.
const Duration limitTimeBackup = Duration(seconds: 15);

/// Limit the size of the backup content that can be downloaded and restored.
///
/// Normal backups are tens of kilobytes in size; This limit prevents the server (or
/// hijacked connection) send hundreds of megabytes until the memory is full.
const int limitSizeBackup = 16 * 1024 * 1024;

/// Limit of `POST /backup` reply body to be read before terminating.
///
/// The contents of the delivery reply have never been used. This number keeps the server in order
/// can't force the app to read the body endlessly after the state
/// known.
const int limitResponseSend = 64 * 1024;

/// Token sent during build:
///
/// ```powershell
/// flutter build apk --release --dart-define-from-file=acisku.token.json
/// ```
///
/// Used only to fill secure storage on new installations; tokens
/// those already on the device are never overwritten.
const String tokenFromBuild = String.fromEnvironment('ACISKU_BACKUP_TOKEN');

/// A place to store reserve tokens.
///
/// Separated as an interface so delivery and recovery can be tested without
/// Android Keystore.
abstract class StorageToken {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

/// Token storage in Android Keystore via `flutter_secure_storage`.
///
/// Tokens have their own Keystore namespace, separate from PIN and backup
/// material, so that failure in one does not delete the other.
/// `resetOnError: false` is used to make decryption failure an error, right?
/// automatic cleaning that removes tokens without a trace.
class SecureTokenStorage implements StorageToken {
  SecureTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage(aOptions: _options),
      _legacy = storage == null
          ? const FlutterSecureStorage(aOptions: _legacyOptions)
          : null;

  static const String key = 'backup_token_v1';

  static const AndroidOptions _options = AndroidOptions(
    storageNamespace: 'acisku_backup',
    resetOnError: false,
  );

  static const AndroidOptions _legacyOptions = AndroidOptions(
    storageNamespace: 'acisku_cadangan',
    resetOnError: false,
  );

  final FlutterSecureStorage _storage;
  final FlutterSecureStorage? _legacy;

  @override
  Future<String?> read() async {
    final current = await _storage.read(key: key);
    if (current != null && current.isNotEmpty) return current;
    final old = await _legacy?.read(key: key);
    if (old == null || old.isEmpty) return current;
    await _storage.write(key: key, value: old);
    try {
      await _legacy?.delete(key: key);
    } on Object {
      // The migrated token is already in the current namespace.
    }
    return old;
  }

  @override
  Future<void> write(String value) async {
    await _storage.write(key: key, value: value);
    try {
      await _legacy?.delete(key: key);
    } on Object {
      // Stale legacy token is harmless once the current token is written.
    }
  }

  @override
  Future<void> delete() async {
    await _storage.delete(key: key);
    try {
      await _legacy?.delete(key: key);
    } on Object {
      // Current token is already deleted.
    }
  }
}

/// One backup file stored on the server.
class BackupInfo {
  const BackupInfo({required this.id, this.time, this.size});

  final String id;
  final DateTime? time;
  final int? size;
}

/// Acisku backup server client.
///
/// All failures are thrown as [RemoteBackupFailure] with that message
/// display safe, so the UI layer does not need to translate HTTP code.
class BackupRemote {
  BackupRemote({http.Client? client, StorageToken? storage, String? urlServer})
    : _client = client ?? http.Client(),
      _storage = storage ?? SecureTokenStorage(),
      _urlServer = urlServer ?? urlServerBackup;

  final http.Client _client;
  final StorageToken _storage;
  final String _urlServer;

  String _server() {
    if (_urlServer.isEmpty) {
      throw const RemoteBackupFailure(
        'Server cadangan belum diatur di build ini.',
        permanent: true,
      );
    }
    return _urlServer;
  }

  /// Fill secure storage with tokens from the build if there are no tokens yet.
  ///
  /// Returns `true` when the token from the build is used. Existing token
  /// is not overwritten, so the token that the user filled in via the application wins.
  Future<bool> prepareToken() async {
    if (tokenFromBuild.isEmpty) return false;
    try {
      final available = await _storage.read();
      if (available != null && available.isNotEmpty) return false;
      await _storage.write(tokenFromBuild);
      return true;
    } on Object {
      return false;
    }
  }

  /// The currently stored token, or `null` if not already set.
  Future<String?> tokenSaved() async {
    try {
      return await _storage.read();
    } on Object {
      return null;
    }
  }

  Future<bool> haveToken() async {
    final token = await tokenSaved();
    return token != null && token.isNotEmpty;
  }

  /// Saves tokens from users to Android Keystore.
  Future<void> saveToken(String token) => _storage.write(token.trim());

  Future<void> deleteToken() => _storage.delete();

  /// Send the backup payload and wait for the results.
  ///
  /// Throws [RemoteBackupFailure] if the token does not yet exist, the server refused, or
  /// network failure — the caller determines whether the message is displayed.
  Future<void> send(Map<String, Object?> payload) async {
    final token = await _token();
    final request = http.Request('POST', Uri.parse('${_server()}/backup'))
      ..headers.addAll(_header(token))
      ..body = jsonEncode(payload);

    final http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(limitTimeBackup);
    } on TimeoutException {
      throw const RemoteBackupFailure(
        'Server cadangan tidak merespons. Coba lagi nanti.',
      );
    } on http.ClientException {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    } on Object {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    }

    // The reply body is not used. Keep reading for a bit then stop:
    // `post` usually holds the entire body in memory, so the server replies
    // hundreds of megabytes can use up RAM even if the contents are never read.
    await _throwitawayBadan(response);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorStatus(response.statusCode);
    }
  }

  /// Discards the reply body without containing it.
  ///
  /// Maximum reads [limitReplySend] then the subscription is cancelled; remainder
  /// body never enters application memory.
  Future<void> _throwitawayBadan(http.StreamedResponse response) async {
    final reader = StreamIterator<List<int>>(response.stream);
    var total = 0;
    try {
      while (total < limitResponseSend && await reader.moveNext()) {
        total += reader.current.length;
      }
    } on Object {
      // The body is not used; Failed to read it is not failed to send.
    } finally {
      try {
        await reader.cancel();
      } on Object {
        // Same: the connection may be forced to close after the status is read.
      }
    }
  }

  /// List of backups on the server, newest first.
  Future<List<BackupInfo>> list() async {
    final token = await _token();
    final text = await _download(Uri.parse('${_server()}/backups'), token);

    final content = _json(text);
    final row = content['backups'];
    if (row is! List) return const [];

    return [
      for (final item in row.whereType<Map>())
        if (item['id'] != null)
          BackupInfo(
            id: item['id'].toString(),
            time: _time(item['time']),
            size: item['bytes'] is num ? (item['bytes'] as num).toInt() : null,
          ),
    ];
  }

  /// Fill one spare, as is.
  Future<Map<String, dynamic>> fetch(String id) async {
    final token = await _token();
    final text = await _download(
      Uri.parse('${_server()}/backup/${Uri.encodeComponent(id)}'),
      token,
    );
    return _json(text);
  }

  /// Downloads the contents of replies with limits that completely stop reading.
  ///
  /// Checking the length after the entire body enters memory does not limit what
  /// pun: servers that send hundreds of megabytes still use up more memory
  /// first. Therefore the reading is done piece by piece and stops
  /// once it crosses [ReserveSizelimit].
  Future<String> _download(Uri address, String token) async {
    final http.StreamedResponse response;
    try {
      response = await _client
          .send(http.Request('GET', address)..headers.addAll(_header(token)))
          .timeout(limitTimeBackup);
    } on TimeoutException {
      throw const RemoteBackupFailure(
        'Server cadangan tidak merespons. Coba lagi nanti.',
      );
    } on http.ClientException {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    } on Object {
      throw const RemoteBackupFailure(
        'Tidak bisa menghubungi server cadangan. Periksa koneksi internet.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorStatus(response.statusCode);
    }

    // Content-Length can be used first so that large bodies are rejected without
    // read at all; the server may not send it.
    final length = response.contentLength;
    if (length != null && length > limitSizeBackup) {
      throw const RemoteBackupFailure(
        'Isi cadangan terlalu besar untuk dipulihkan di perangkat ini.',
      );
    }

    final piece = <int>[];
    var total = 0;
    await for (final part in response.stream) {
      total += part.length;
      if (total > limitSizeBackup) {
        throw const RemoteBackupFailure(
          'Isi cadangan terlalu besar untuk dipulihkan di perangkat ini.',
        );
      }
      piece.addAll(part);
    }

    try {
      return utf8.decode(piece);
    } on FormatException {
      throw const RemoteBackupFailure(
        'Balasan server cadangan tidak dikenali.',
      );
    }
  }

  Future<String> _token() async {
    final String? token;
    try {
      token = await _storage.read();
    } on Object {
      throw const RemoteBackupFailure(
        'Token cadangan tidak bisa dibaca di perangkat ini.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const RemoteBackupFailure('Token cadangan belum diatur.');
    }
    return token;
  }

  Map<String, String> _header(String token) => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  /// One stop for all requests: uniformize network and code failures
  /// HTTP becomes Indonesian language messages.
  RemoteBackupFailure _errorStatus(int status) {
    return switch (status) {
      // Incorrect tokens will not become correct with retries, so
      // its failure is logged and displayed until the user replaces it.
      401 || 403 => const RemoteBackupFailure(
        'Token cadangan salah atau tidak berlaku.',
        permanent: true,
      ),
      404 => const RemoteBackupFailure('Cadangan tidak ditemukan di server.'),
      429 => const RemoteBackupFailure(
        'Terlalu banyak permintaan ke server. Coba lagi sebentar.',
      ),
      _ => const RemoteBackupFailure(
        'Server cadangan sedang bermasalah. Coba lagi nanti.',
      ),
    };
  }

  Map<String, dynamic> _json(String text) {
    try {
      final content = jsonDecode(text);
      if (content is Map<String, dynamic>) return content;
      if (content is Map) return content.cast<String, dynamic>();
    } on FormatException {
      // Fall into error below.
    }
    throw const RemoteBackupFailure('Balasan server cadangan tidak dikenali.');
  }

  /// The server can send the time as ISO-8601 or epoch (seconds/milliseconds).
  DateTime? _time(Object? value) {
    if (value is num) {
      final number = value.toInt();
      final milliseconds = number > 100000000000 ? number : number * 1000;
      return DateTime.fromMillisecondsSinceEpoch(milliseconds);
    }
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed.toLocal();
      final number = int.tryParse(value);
      if (number != null) return _time(number);
    }
    return null;
  }
}
