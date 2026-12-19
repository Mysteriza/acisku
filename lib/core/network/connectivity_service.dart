import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Internet connectivity monitoring for all applications.
///
/// The application can still be used completely without a network (local database), so
/// This status is only used to decide whether automatic backup is allowed
/// executed.
///
/// Deliberately not using additional packages: checking is done by request
/// lightweight to public 204 endpoints, using `http` which is already a dependency
/// application.
class ConnectionService {
  ConnectionService({
    http.Client? client,
    this.pauseOffline = const Duration(seconds: 15),
    this.pauseOnline = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// Pause checking when offline — more often so the application is fast
  /// returns to normal once network is available.
  final Duration pauseOffline;

  /// Pause checking while online — looser to save battery.
  final Duration pauseOnline;

  /// `true` if the last request was successful. Initial value `true`: application
  /// considered online until the first check proves otherwise, so
  /// Backups aren't skipped just because they haven't been checked out.
  final ValueNotifier<bool> online = ValueNotifier<bool>(true);

  Timer? _timer;
  bool _sedangCheck = false;
  bool _running = false;
  bool _thrownaway = false;

  /// Initiate regular monitoring. Safe to be called more than once.
  void start() {
    if (_running || _thrownaway) return;
    _running = true;
    unawaited(checkNow());
  }

  /// Stop monitoring (used when a provider is removed).
  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Check current connectivity and update [online].
  ///
  /// Never throws: network failure just means `false`.
  Future<bool> checkNow() async {
    if (_thrownaway) return false;
    if (_sedangCheck) return online.value;

    _sedangCheck = true;
    var results = false;
    try {
      final response = await _client
          .get(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      results = response.statusCode == 204 || response.statusCode == 200;
    } on Object {
      results = false;
    } finally {
      _sedangCheck = false;
    }

    if (_thrownaway) return results;
    _update(results);
    _scheduleitRepeat();
    return results;
  }

  void _update(bool nilai) {
    if (online.value == nilai) return;
    // Wrapped in microtask: listeners can trigger async jobs without
    // interfere with the value notifier notification itself.
    online.value = nilai;
  }

  void _scheduleitRepeat() {
    if (!_running || _thrownaway) return;
    _timer?.cancel();
    _timer = Timer(online.value ? pauseOnline : pauseOffline, () {
      unawaited(checkNow());
    });
  }

  /// Force checking right after the application returns to the front.
  void refresh() {
    if (_thrownaway) return;
    unawaited(checkNow());
  }

  void dispose() {
    _thrownaway = true;
    stop();
    online.dispose();
    _client.close();
  }
}
