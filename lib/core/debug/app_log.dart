import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// Severity of one structured application log event.
enum AppLogLevel { info, warning, error }

/// Stable feature areas used by the structured logger.
enum AppLogArea {
  app,
  navigation,
  action,
  settings,
  backup,
  security,
  ai,
  bank,
  lock,
  onboarding,
  widget,
}

/// Structured, production-safe application logger.
///
/// Writes only when the user enables **Debugging mode** in Settings, so normal
/// production use performs no file I/O. Every row contains a level, area,
/// snake_case event name, and an allowlisted JSON field map. Free-form messages,
/// monetary values, PINs, tokens, notes, and error messages are never written;
/// only the error runtime type and an optional stack trace are recorded.
class AppLog {
  AppLog._();

  static final AppLog instance = AppLog._();

  static const String nameFile = 'debug.log';

  /// Debugging mode marker. Separate file so "Delete log" does not disable mode.
  static const String nameMarker = 'debug.active';

  static const int _limitByte = 256 * 1024;
  static const int _leaveitByte = 128 * 1024;
  static const int _maxFieldLength = 80;
  static const int _maxTraceLength = 4000;

  /// Field names that are structurally safe to record.
  ///
  /// Keys such as pin, token, amount, balance, note, name, email, and path are
  /// intentionally absent, so a future careless call site cannot leak them.
  static const Set<String> _allowedFields = {
    'operation',
    'count',
    'mode',
    'state',
    'route',
    'source',
    'status',
    'result',
    'type',
    'kind',
    'enabled',
    'destination',
    'permanent',
    'duration_s',
    'step',
    'reason',
    'provider',
    'active',
  };

  static final RegExp _eventPattern = RegExp(r'^[a-z][a-z0-9_]{0,47}$');
  static final RegExp _fieldStringPattern = RegExp(
    r'^[A-Za-z0-9 _.,:()/_-]{1,80}$',
  );
  static final RegExp _looksSensitive = RegExp(
    r'Rp\s?\d|\d{4,}',
    caseSensitive: false,
  );

  bool _active = false;
  File? _file;
  Future<void> _antre = Future<void>.value();

  bool get active => _active;

  Future<void> load() async {
    try {
      final marker = await _fileMarker();
      _active = await marker.exists();
    } on Object {
      _active = false;
    }
  }

  Future<void> setActive(bool value) async {
    _active = value;
    try {
      final marker = await _fileMarker();
      if (value) {
        await marker.writeAsString(
          '${DateTime.now().toIso8601String()}\n',
          flush: true,
        );
        _recordRow(
          composeRow(
            level: AppLogLevel.info,
            area: AppLogArea.app,
            event: 'debug_mode_enabled',
          ),
        );
      } else if (await marker.exists()) {
        await marker.delete();
      }
    } on Object {
      _active = false;
    }
  }

  Future<String?> location() async {
    try {
      return (await _fileLog()).path;
    } on Object {
      return null;
    }
  }

  void info(
    AppLogArea area,
    String event, {
    Map<String, Object?> fields = const {},
  }) => _record(AppLogLevel.info, area, event, fields);

  void warning(
    AppLogArea area,
    String event, {
    Map<String, Object?> fields = const {},
  }) => _record(AppLogLevel.warning, area, event, fields);

  /// Records an error using only its runtime type, never its message.
  ///
  /// Error messages may contain money amounts, PINs, or raw INSERT parameters
  /// from SQLite, while debug.log is an unencrypted readable file.
  void error(
    AppLogArea area,
    String event, {
    Object? error,
    StackTrace? trace,
    Map<String, Object?> fields = const {},
  }) {
    _record(AppLogLevel.error, area, event, fields, error: error);
    if (trace != null) {
      final flattened = trace
          .toString()
          .replaceAll('\r', ' ')
          .replaceAll('\n', ' | ')
          .trim();
      final capped = flattened.length > _maxTraceLength
          ? flattened.substring(0, _maxTraceLength)
          : flattened;
      _recordRow(
        '${DateTime.now().toIso8601String()} '
        '[${AppLogLevel.error.name.toUpperCase()}] [${area.name}] '
        'stack_trace $capped',
      );
    }
  }

  void _record(
    AppLogLevel level,
    AppLogArea area,
    String event,
    Map<String, Object?> fields, {
    Object? error,
  }) {
    if (!_active) return;
    _recordRow(
      composeRow(
        level: level,
        area: area,
        event: event,
        fields: fields,
        error: error,
      ),
    );
  }

  /// Composes one safe structured row. Public for unit testing without files.
  static String composeRow({
    required AppLogLevel level,
    required AppLogArea area,
    required String event,
    Map<String, Object?> fields = const {},
    Object? error,
    DateTime? time,
  }) {
    final safeEvent = _eventPattern.hasMatch(event) ? event : 'invalid_event';
    final safeFields = _safeFields(fields);
    final jsonPart = safeFields.isEmpty ? '' : ' ${jsonEncode(safeFields)}';
    final errorPart = error == null ? '' : ' error=${error.runtimeType}';
    final row =
        '${(time ?? DateTime.now()).toIso8601String()} '
        '[${level.name.toUpperCase()}] [${area.name}] '
        '$safeEvent$jsonPart$errorPart';
    return row.replaceAll('\r', ' ').replaceAll('\n', ' ');
  }

  static Map<String, Object?> _safeFields(Map<String, Object?> fields) {
    final result = <String, Object?>{};
    final keys = fields.keys.where(_allowedFields.contains).toList()..sort();
    for (final key in keys) {
      final value = fields[key];
      if (value is bool || value is int) {
        result[key] = value;
      } else if (value is String) {
        final trimmed = value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
        if (trimmed.isEmpty) continue;
        if (trimmed.length > _maxFieldLength ||
            !_fieldStringPattern.hasMatch(trimmed) ||
            _looksSensitive.hasMatch(trimmed)) {
          result[key] = '[redacted]';
        } else {
          result[key] = trimmed;
        }
      } else if (value != null) {
        result[key] = '[redacted]';
      }
    }
    return result;
  }

  void _recordRow(String row) {
    if (!_active) return;
    final clean = row.replaceAll('\r', ' ').replaceAll('\n', ' ');
    _antre = _antre.then((_) => _write(clean)).catchError((Object _) {});
  }

  Future<void> _write(String row) async {
    try {
      final file = await _fileLog();
      await _potongWhenLarge(file);
      await file.writeAsString('$row\n', flush: true, mode: FileMode.append);
    } on Object {
      // Failure to write logs must not disrupt the application.
    }
  }

  Future<String> read() async {
    try {
      final file = await _fileLog();
      if (!await file.exists()) return '';
      return await file.readAsString();
    } on Object {
      return '';
    }
  }

  Future<void> clear() async {
    try {
      final file = await _fileLog();
      if (await file.exists()) await file.delete();
    } on Object {
      // Nothing needs to be done: the old contents remain.
    }
  }

  Future<void> _potongWhenLarge(File file) async {
    if (!await file.exists()) return;
    if (await file.length() <= _limitByte) return;

    final content = await file.readAsString();
    final potong = content.length > _leaveitByte
        ? content.substring(content.length - _leaveitByte)
        : content;
    final clean = potong.contains('\n')
        ? potong.substring(potong.indexOf('\n') + 1)
        : potong;
    await file.writeAsString(
      '${DateTime.now().toIso8601String()} '
      '[INFO] [app] log_truncated\n$clean',
      flush: true,
    );
  }

  Future<Directory> _directory() => getApplicationDocumentsDirectory();

  Future<File> _fileLog() async =>
      _file ??= File('${(await _directory()).path}/$nameFile');

  Future<File> _fileMarker() async =>
      File('${(await _directory()).path}/$nameMarker');
}

/// Logs page movements with structured route fields when debugging mode is on.
class NavigationTracker extends NavigatorObserver {
  NavigationTracker();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLog.instance.info(
      AppLogArea.navigation,
      'page_open',
      fields: {'route': _name(route)},
    );
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLog.instance.info(
      AppLogArea.navigation,
      'page_close',
      fields: {'route': _name(route)},
    );
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute == null) return;
    AppLog.instance.info(
      AppLogArea.navigation,
      'page_replace',
      fields: {'route': _name(newRoute)},
    );
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AppLog.instance.info(
      AppLogArea.navigation,
      'page_remove',
      fields: {'route': _name(route)},
    );
  }

  String _name(Route<dynamic> route) {
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    return route.runtimeType.toString();
  }
}
