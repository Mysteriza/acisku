import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/debug/app_log.dart';
import '../../core/providers.dart';
import '../../core/stream_providers.dart';
import '../notifications/notification_service.dart';
import 'home_widget_service.dart';

/// Widget refresh timeout.
///
/// Platform channels can never answer (plugin not installed, screen
/// main not ready). Without this limit, the summoner who was waiting for him came along
/// hanging: the wallet sheet never closes and the Save button is locked
/// even though the data is already saved.
const Duration _limitRefresh = Duration(seconds: 3);

/// Refreshes the numbers on the home screen widget from the database.
///
/// Called when the application is opened and after each change
/// affects the balance, so that the widget never displays stale numbers.
///
/// **Failure here should not fail the save.** Widgets are just that
/// additional display: the data is already saved before this function is called, so
/// errors or delays are reported to the log and not thrown to the caller.
Future<void> syncWidget(WidgetRef ref) async {
  try {
    await _refresh(ref).timeout(_limitRefresh);
  } on TimeoutException {
    AppLog.instance.warning(
      AppLogArea.widget,
      'widget_refresh_timeout',
      fields: {'duration_s': _limitRefresh.inSeconds},
    );
  } on Object catch (error) {
    // Note it down, not ignore it: stale widgets are still worth noting.
    AppLog.instance.warning(
      AppLogArea.widget,
      'widget_refresh_failed',
      fields: {'type': error.runtimeType.toString()},
    );
  }
}

Future<void> _refresh(WidgetRef ref) async {
  final db = await ref.read(appDatabaseProvider.future);
  final summary = await db.watchSummaryDay(DateTime.now()).first;
  final components = await readComponentsBalance(ref);
  final totalBalance = totalComponentsBalance(components);
  await HomeWidgetService.sync(
    totalBalance: totalBalance,
    expenseDayThis: summary.outflow,
    incomeDayThis: summary.inflow,
  );
  await _scheduleitSummaryNight(ref, components);
}

/// Maintain the contents of the balance summary following the last balance.
///
/// This function also runs every time the widget number is refreshed — after
/// transactions are saved, wallets are changed, or apps are opened — resulting in notifications
/// 21:00 does not carry yesterday's balance.
Future<void> _scheduleitSummaryNight(
  WidgetRef ref,
  List<ComponentsBalance> balance,
) async {
  try {
    final repo = await ref.read(settingsRepositoryProvider.future);
    if (!await repo.summaryNightActive()) return;
    final time = await repo.summaryNightTime();
    await NotificationService().scheduleNightlySummary(
      hour: time.hour,
      minute: time.minute,
      balance: balance,
    );
  } on Object {
    // The summary is just a supplement; failure should not derail
    // data saving or widget refresh.
  }
}
