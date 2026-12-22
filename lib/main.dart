import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/debug/log_debug.dart';
import 'core/format/format.dart';
import 'services/notifications/notification_service.dart';
import 'services/widget_bridge/home_widget_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Debugging mode is read first so that errors occur when opening the application
  // also recorded, not just events after the database is open.
  final log = LogDebug.instance;
  await log.load();
  _installCatcherError(log);
  log.info('Aplikasi dibuka.');

  // No wait: the lock screen should appear on the first frame. Formatter
  // Indonesian date is only used after the screen is open.
  unawaited(initializeDateFormatting(kLocaleId));

  // Tapping reminders should land in the notes form, not Home. Preparing
  // the notification plugin must not delay the lock screen: it runs in
  // parallel, and MainShell waits for it before checking a pending action.
  // Timezone data is not loaded here.
  unawaited(
    NotificationService().prepare().catchError((
      Object error,
      StackTrace trace,
    ) {
      log.error('Notifikasi gagal disiapkan', error, trace);
    }),
  );

  runApp(const ProviderScope(child: AciskuApp()));

  // The home screen widget only needs to be set up after the first frame appears,
  // so that there are no platform calls holding up the application.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(HomeWidgetService.prepare());
  });
}

/// Forwards unhandled errors to `debug.log`.
///
/// Flutter's default behavior (print to console) still works through
/// [DefaultError], so no information is lost in debugging mode
/// dead.
void _installCatcherError(LogDebug log) {
  final errorDefault = FlutterError.onError;

  FlutterError.onError = (detail) {
    log.error(
      'Galat kerangka: ${detail.library}',
      detail.exception,
      detail.stack,
    );
    errorDefault?.call(detail);
  };

  PlatformDispatcher.instance.onError = (error, trace) {
    log.error('Galat tak tertangani', error, trace);
    return false;
  };
}
