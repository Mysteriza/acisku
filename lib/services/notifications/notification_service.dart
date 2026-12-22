import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/format/format.dart';
import '../../core/settings/reminder.dart';

/// One wallet balance for summary notification body.
typedef BalanceSummary = ({String name, int balance});

/// Summary text: one line per wallet, then the total.
String balanceSummaryText(List<BalanceSummary> balance) {
  final total = balance.fold<int>(0, (amount, row) => amount + row.balance);
  if (balance.isEmpty) {
    return 'Belum ada dompet. Total: ${formatRupiah(total)}';
  }
  return [
    for (final row in balance) '${row.name}: ${formatRupiah(row.balance)}',
    'Total: ${formatRupiah(total)}',
  ].join('\n');
}

/// Daily reminder. The numbers follow user-generated lists.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Reminder notification id uses a fixed range so it's easy to cancel
  /// completely before drawing up a new schedule.
  static const int _idStart = 1001;
  static const int _idEnd = 1100;
  static const String _channel = 'acisku_pengingat';

  /// Fixed ID for nightly balance summary; outside the reminder range.
  static const int idSummaryNight = 900;
  static const String _summaryChannel = 'acisku_ringkasan';

  /// Reminder notification payload: tapping it opens the notes form.
  static const String actionAdd = 'add';

  /// The knock that comes when the application is already running.
  static final StreamController<String> _knock =
      StreamController<String>.broadcast();

  /// Undone notification taps.
  ///
  /// Stored in memory so the tap doesn't disappear when the application has time
  /// locked: the application framework is discarded upon lock, then rebuilt
  /// after the PIN is correct and reading the same action.
  static String? _actionDelayed;

  static Stream<String> get knock => _knock.stream;

  /// Actions waiting to be performed, or `null` if none exist.
  static String? actionWaiting() => _actionDelayed;

  /// Mark actions as done so they are not repeated.
  static void finishAction() => _actionDelayed = null;

  static String? _actionFromPayload(String? payload) =>
      payload == actionAdd ? actionAdd : null;

  bool _ready = false;
  bool _timezoneReady = false;
  Future<void>? _preparing;

  /// Setting up the plugin and reading the tap that opens the app.
  ///
  /// Called early from `main()` in parallel with the first frame so the lock
  /// screen is not delayed. All callers share one initialization; launch
  /// details are read only once. Time zone data is not touched here — it is
  /// only needed when a reminder is scheduled.
  Future<void> prepare() {
    if (_ready) return Future<void>.value();
    return _preparing ??= _doPrepare();
  }

  Future<void> _doPrepare() async {
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(
        settings: const InitializationSettings(android: android),
        onDidReceiveNotificationResponse: (response) {
          final action = _actionFromPayload(response.payload);
          if (action == null) return;
          _actionDelayed = action;
          _knock.add(action);
        },
      );

      try {
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) {
          final action = _actionFromPayload(
            launch?.notificationResponse?.payload,
          );
          if (action != null) _actionDelayed = action;
        }
      } on Object {
        // Without details the application launch continues; most distant reminder
        // tapping just opens Home as usual.
      }

      _ready = true;
    } on Object {
      _preparing = null;
      rethrow;
    }
  }

  /// Time zone data is only needed when creating a schedule, not during the application
  /// opened — loading it early delays the first screen for no benefit.
  Future<void> _prepareTimezone() async {
    if (_timezoneReady) return;

    tzdata.initializeTimeZones();
    // The time zone is taken from the device. `timezone` documentation states
    // the package can't read the device's own zone and suggest
    // `flutter_timezone`; setting "Asia/Jakarta" makes the reminder sound
    // at the wrong time once the user is in another zone.
    tz.setLocalLocation(tz.getLocation(await _deviceTimezoneName()));
    _timezoneReady = true;
  }

  /// Device time zone name, e.g. `Asia/Jakarta`.
  ///
  /// If the platform does not respond, the schedule uses the current device offset
  /// instead — not a fixed zone — so that the reminder clock keeps track
  /// users, not factories.
  Future<String> _deviceTimezoneName() async {
    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      if (timezone.identifier.isNotEmpty) return timezone.identifier;
    } on Object {
      // Left: the backup below still produces the correct schedule.
    }

    final offset = DateTime.now().timeZoneOffset;
    for (final name in tz.timeZoneDatabase.locations.keys) {
      if (tz.getLocation(name).currentTimeZone.offset == offset) return name;
    }
    return 'UTC';
  }

  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Request precision alarm permission (Android 12+).
  ///
  /// Following the official Android flow: check with `canScheduleExactAlarms()`,
  /// then go to the "Alarms & reminders" screen if not already allowed. Return
  /// `true` if a precision schedule may be used.
  Future<bool> requestPermissionPrecision() async {
    await prepare();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    if (await canScheduleExact()) return true;
    final given = await android.requestExactAlarmsPermission() ?? false;
    return given || await canScheduleExact();
  }

  /// Does Android allow precision schedules at this time.
  ///
  /// `false` means the reminder remains scheduled in imprecise mode
  /// (Android can delay it up to an hour), so the Reminder screen gives
  /// knows the user and offers a button to activate it.
  Future<bool> canScheduleExact() async {
    await prepare();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  /// Reorder all reminders: old schedules are canceled first,
  /// then each active reminder is scheduled daily at its own hour.
  Future<void> scheduleitList(List<Reminder> list) async {
    await prepare();
    await _prepareTimezone();
    for (var id = _idStart; id <= _idEnd; id++) {
      await _plugin.cancel(id: id);
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    // Precision where permitted; Otherwise, the schedule remains fashioned
    // not precise so that the reminder doesn't disappear completely.
    final mode = await android?.canScheduleExactNotifications() == true
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final active = [
      for (final p in list)
        if (p.active) p,
    ]..sort((a, b) => a.minuteDayThis.compareTo(b.minuteDayThis));

    for (var i = 0; i < active.length && i < _idEnd - _idStart; i++) {
      final p = active[i];
      final now = tz.TZDateTime.now(tz.local);
      var schedule = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        p.hour,
        p.minute,
      );
      if (!schedule.isAfter(now)) {
        schedule = schedule.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id: _idStart + i,
        title: 'Acisku',
        body: p.message.isEmpty
            ? 'Sudah catat pengeluaran hari ini?'
            : p.message,
        scheduledDate: schedule,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channel,
            'Pengingat harian',
            channelDescription: 'Pengingat mencatat transaksi',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: mode,
        matchDateTimeComponents: DateTimeComponents.time,
        // Reminder taps land on the notes form, not Home.
        payload: actionAdd,
      );
    }
  }

  /// Schedule balance summaries at user-selected hours.
  ///
  /// The content of the notification is compiled when scheduling, not when it sounds. Because of that
  /// the caller is obliged to reschedule every time the balance changes or page
  /// settings opened; `widget_sync` does it after every change
  /// which affects the balance.
  Future<void> scheduleNightlySummary({
    required int hour,
    required int minute,
    required List<BalanceSummary> balance,
  }) async {
    await prepare();
    await _prepareTimezone();
    await _plugin.cancel(id: idSummaryNight);

    final now = tz.TZDateTime.now(tz.local);
    var schedule = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!schedule.isAfter(now)) {
      schedule = schedule.add(const Duration(days: 1));
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final mode = await android?.canScheduleExactNotifications() == true
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final badan = balanceSummaryText(balance);
    await _plugin.zonedSchedule(
      id: idSummaryNight,
      title: 'Ringkasan saldo',
      body: badan,
      scheduledDate: schedule,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _summaryChannel,
          'Ringkasan saldo malam',
          channelDescription: 'Sisa saldo tiap dompet dan totalnya',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          // Balance is not displayed on the lock screen: this notification is loading
          // financial data and can be read by other people holding the device.
          visibility: NotificationVisibility.private,
          styleInformation: BigTextStyleInformation(
            badan,
            contentTitle: 'Ringkasan saldo',
            summaryText: 'Sisa saldo tiap dompet',
          ),
        ),
      ),
      androidScheduleMode: mode,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelSummaryNight() async {
    await prepare();
    await _plugin.cancel(id: idSummaryNight);
  }

  Future<void> cancel() async {
    await prepare();
    for (var id = _idStart; id <= _idEnd; id++) {
      await _plugin.cancel(id: id);
    }
    await _plugin.cancel(id: idSummaryNight);
  }

  Future<int> amountScheduled() async {
    await prepare();
    return (await _plugin.pendingNotificationRequests()).length;
  }
}
