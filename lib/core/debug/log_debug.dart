import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// Debug log level. Only three levels: enough to separate the currents
/// normal of things that need to be checked.
enum RateLog { info, warning, error }

/// Application event logger to file `debug.log`.
///
/// Only writes when user turns on **Debugging mode** in Settings.
/// When it dies, no files are written and there is no significant cost: every
/// the call only checks one boolean.
///
/// The file is intentionally small (auto-truncated at 256 KB) so that it doesn't
/// uses up device storage even if left on for days.
class LogDebug {
  LogDebug._();

  static final LogDebug instance = LogDebug._();

  static const String nameFile = 'debug.log';

  /// Debugging mode marker. Separate files, not lines in `debug.log`,
  /// so that "Delete log" doesn't turn off the mode.
  static const String nameMarker = 'debug.active';

  static const int _limitByte = 256 * 1024;
  static const int _leaveitByte = 128 * 1024;

  bool _active = false;
  File? _file;
  Future<void> _antre = Future<void>.value();

  bool get active => _active;

  /// Reads debugging mode state from storage.
  ///
  /// Called before the application is run to cause an error during premature opening
  /// also recorded.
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
        record(RateLog.info, 'Mode debugging dinyalakan.');
      } else if (await marker.exists()) {
        await marker.delete();
      }
    } on Object {
      // Storage cannot be written: fixed mode is considered off.
      _active = false;
    }
  }

  /// Location `debug.log`, or `null` if the application storage is not readable.
  Future<String?> location() async {
    try {
      return (await _fileLog()).path;
    } on Object {
      return null;
    }
  }

  void info(String message) => record(RateLog.info, message);

  void warning(String message) => record(RateLog.warning, message);

  void error(String message, [Object? error, StackTrace? trace]) {
    // Only **type** of error is logged, not the message.
    //
    // The error message may contain the amount amount of money: `DanaTidakCukupFailure` mentions
    // remaining funds, and `SqliteException` from `CHECK`/foreign key violations
    // includes all parameters `INSERT` — including amount and id.
    // `debug.log` is a regular file in application storage, not a database
    // is encrypted, and its contents can be copied via the Debug log screen. Project rules
    // prohibits amount entry there, so valuable technical details remain
    // taken from the error type and stack trace, not from the message.
    final additional = error == null ? '' : ' · ${error.runtimeType}';
    record(RateLog.error, '$message$additional');
    if (trace != null) record(RateLog.error, trace.toString().trimRight());
  }

  /// Log lines ready to be written.
  ///
  /// Separated from [note] so that the "no amount" rule can be tested without
  /// touch file: test no need to turn on debugging or write mode
  /// anything to device storage.
  static String composeRow({
    required RateLog rate,
    required String message,
    Object? error,
    DateTime? time,
  }) {
    final content = error == null ? message : '$message · ${error.runtimeType}';
    return '${(time ?? DateTime.now()).toIso8601String()} '
        '[${rate.name.toUpperCase()}] '
        '${content.replaceAll('\r', ' ⏎ ').replaceAll('\n', ' ⏎ ')}';
  }

  /// Write one line. Writes are queued so that rows do not overlap
  /// when several events occur at the same time.
  void record(RateLog rate, String message) {
    if (!_active) return;
    final row = composeRow(rate: rate, message: message);
    _antre = _antre.then((_) => _write(row)).catchError((Object _) {});
  }

  Future<void> _write(String row) async {
    try {
      final file = await _fileLog();
      await _potongWhenLarge(file);
      await file.writeAsString('$row\n', flush: true, mode: FileMode.append);
    } on Object {
      // Failure to write logs should not disrupt the application.
    }
  }

  /// Fill in `debug.log`, or an empty string if it doesn't already exist.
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

  /// Trims files that cross the line, leaving the newest section.
  Future<void> _potongWhenLarge(File file) async {
    if (!await file.exists()) return;
    if (await file.length() <= _limitByte) return;

    final content = await file.readAsString();
    final potong = content.length > _leaveitByte
        ? content.substring(content.length - _leaveitByte)
        : content;
    // The first row of cuts will almost certainly split; throw away.
    final clean = potong.contains('\n')
        ? potong.substring(potong.indexOf('\n') + 1)
        : potong;
    await file.writeAsString(
      '${DateTime.now().toIso8601String()} [INFO] Log dipotong.\n$clean',
      flush: true,
    );
  }

  Future<Directory> _directory() => getApplicationDocumentsDirectory();

  Future<File> _fileLog() async =>
      _file ??= File('${(await _directory()).path}/$nameFile');

  Future<File> _fileMarker() async =>
      File('${(await _directory()).path}/$nameMarker');
}

/// Logs page movements when debugging mode is on.
///
/// Name taken from [RouteSettings.name]; pages that are not given a fixed name
/// recorded as the route type so that the sequence of events is not missing.
class NavigationTracker extends NavigatorObserver {
  NavigationTracker();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    LogDebug.instance.info('[layar] buka ${_name(route)}');
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    LogDebug.instance.info('[layar] tutup ${_name(route)}');
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute == null) return;
    LogDebug.instance.info('[layar] ganti ${_name(newRoute)}');
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    LogDebug.instance.info('[layar] lepas ${_name(route)}');
  }

  String _name(Route<dynamic> route) {
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    return route.runtimeType.toString();
  }
}
