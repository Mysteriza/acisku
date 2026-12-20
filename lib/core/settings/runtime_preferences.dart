import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/notifications/notification_service.dart';
import '../../services/widget_bridge/home_widget_service.dart';
import '../debug/log_debug.dart';
import '../providers.dart';
import '../stream_providers.dart';

/// Translates stored values into theme mode.
ThemeMode themeModeFrom(String value) => switch (value) {
  'light' => ThemeMode.light,
  'dark' => ThemeMode.dark,
  _ => ThemeMode.system,
};

/// Apply the saved theme to the display layer.
///
/// Used when the application is opened and after backup restoration. Previously
/// preferences are only read when the Settings page is opened, so the app
/// can appear with a system theme even if the user chooses dark or light.
Future<void> loadPreferencesSaved(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);
  final mode = themeModeFrom(await repo.theme());
  ref.read(themeProvider.notifier).state = mode;
  ref.read(includeTargetsInTotalProvider.notifier).state = await repo
      .includeTargetsInTotal();
}

/// Reorder all reminders from saved preferences.
///
/// It needs to be run after recovery because the notification schedule is live in the system,
/// not in a recently replaced database.
Future<void> composeRepeatReminder(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);
  final list = await repo.reminderList();
  final service = NotificationService();
  await service.scheduleitList(list);

  // The balance summary is also reorganized: the schedule lives in the system, not in
  // recently replaced database.
  if (await repo.summaryNightActive()) {
    final components = await readComponentsBalance(ref);
    final time = await repo.summaryNightTime();
    await service.scheduleNightlySummary(
      hour: time.hour,
      minute: time.minute,
      balance: components,
    );
  } else {
    await service.cancelSummaryNight();
  }
}

/// Copying the Android side read switches to the correct places.
///
/// Two preferences live in two places at once: the reserved value is in
/// database, while the user is on the Android side — `BankNotificationService`
/// reads widget storage, and debugging mode reads from bookmark files
/// before the database opens. This function bridges the two.
///
/// Called after restore to allow configuration from live backup
/// applies, and when the Settings page is opened to clear the difference —
/// including installations that have already turned on the switch before the value starts
/// stored in the database (those values are adopted, not overwritten).
Future<void> applySwitchAndroid(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);

  final bankSaved = await repo.readBankSaved();
  final bank = bankSaved ?? await HomeWidgetService.readBankActive();
  if (bankSaved == null) await repo.setReadBankActive(bank);
  await HomeWidgetService.setReadBank(bank);

  final debugSaved = await repo.debugSaved();
  final debug = debugSaved ?? LogDebug.instance.active;
  if (debugSaved == null) await repo.setDebugActive(debug);
  if (debug != LogDebug.instance.active) {
    await LogDebug.instance.setActive(debug);
  }
  await HomeWidgetService.setDebugActive(debug);
}

/// Implements all preferences that can change while the application is running.
Future<void> applyPreferencesSaved(WidgetRef ref) async {
  await loadPreferencesSaved(ref);
  await composeRepeatReminder(ref);
  await applySwitchAndroid(ref);
}
