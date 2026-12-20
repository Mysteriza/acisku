import 'dart:convert';

import 'package:home_widget/home_widget.dart';

import '../../core/format/format.dart';
import '../notifications/bank_parser.dart';

/// Data bridge to 4x2 home screen widgets.
///
/// Only summary figures are sent, never a list of transactions.
class HomeWidgetService {
  static const String nameWidgetAndroid = 'AciskuWidgetProvider';

  static const String keyTotalBalance = 'w_total_balance';
  static const String keyExpense = 'w_expense_today';
  static const String keyIncome = 'w_income_today';

  /// The date (`yyyy-MM-dd`) to which the incoming/outgoing numbers refer.
  ///
  /// The widget redraws stored numbers without being able to read the database
  /// encrypted, so without this marker yesterday's numbers still appear as
  /// "today" after midnight. `AciskuWidgetProvider` compares them
  /// with the device date and displays Rp0 when the day has passed.
  static const String keyDate = 'w_date';

  /// The action requested from the widget, written `MainActivity` during the activity
  /// launched with the URI `acisku://add` or `acisku://record-bank`.
  static const String keyAction = 'w_action';
  static const String actionAdd = 'add';
  static const String actionRecordBank = 'record_bank';

  /// The installation nonce on the widget action URI, written Android side (`WidgetAction`).
  static const String keyNonceAction = 'w_action_nonce';

  /// The bank candidate ID brought by the notification tap is written `MainActivity`.
  static const String keyActionCandidate = 'w_action_candidate';

  /// Debugging mode switch mirror for Android side.
  ///
  /// `LogDebug` marks the file passing mode in the application storage, whereas
  /// `BankNotificationService` runs without Flutter engine. This value is
  /// Read it before writing activity notes.
  static const String keyDebugActive = 'w_debug';

  /// Logs background activity from the Android side, one line per event.
  static const String keyLogBank = 'w_log_bank';

  /// Reads `BankNotificationService` (Kotlin) before processing notifications.
  /// Stored in the same storage so that one switch is enough.
  static const String keyReadBank = 'w_read_bank';
  static const String keyCandidateBank = 'w_candidate_bank';

  static Future<void> prepare() async {
    await HomeWidget.setAppGroupId('group.com.acisku.acisku');
  }

  static Future<void> sync({
    required int totalBalance,
    required int expenseDayThis,
    required int incomeDayThis,
  }) async {
    await HomeWidget.saveWidgetData<String>(
      keyTotalBalance,
      formatRupiah(totalBalance),
    );
    await HomeWidget.saveWidgetData<String>(
      keyExpense,
      formatRupiah(expenseDayThis),
    );
    await HomeWidget.saveWidgetData<String>(
      keyIncome,
      formatRupiah(incomeDayThis),
    );
    await HomeWidget.saveWidgetData<String>(keyDate, dateDayThis());
    await HomeWidget.updateWidget(androidName: nameWidgetAndroid);
    await scheduleitRefreshment();
  }

  /// `yyyy-MM-dd` today by device.
  ///
  /// The format should be the same as what the Kotlin side reads; without leading zero,
  /// "2026-1-5" will not match `LocalDate` output.
  static String dateDayThis([DateTime? now]) {
    final time = now ?? DateTime.now();
    final month = time.month.toString().padLeft(2, '0');
    final day = time.day.toString().padLeft(2, '0');
    return '${time.year}-$month-$day';
  }

  /// Having the system redraw widgets just after midnight.
  ///
  /// This is the plugin's official API (`scheduleWidgetUpdates`), not an artificial alarm
  /// itself: plugin that sets up alarms, handles reboots, and selects modes
  /// imprecise if precision alarm permission is not granted. Fixed widget
  /// refresh yourself every 30 minutes via `updatePeriodMillis`, so this is the schedule
  /// just makes the change of day look on time.
  static Future<void> scheduleitRefreshment() async {
    final now = DateTime.now();
    final centerNight = DateTime(now.year, now.month, now.day + 1);
    try {
      await HomeWidget.scheduleWidgetUpdates([
        centerNight,
        centerNight.add(const Duration(days: 1)),
      ], androidName: nameWidgetAndroid);
    } on Object {
      // Scheduling just speeds things up; the numbers stay correct because of the widget
      // compares the date when it is redrawn every 30 minutes.
    }
  }

  // ── Bank transaction detection ────────────────────────────────

  /// Turns bank notification reading on or off.
  ///
  /// The value is read by Kotlin on every incoming notification, so it takes effect
  /// directly without needing to reopen the application.
  static Future<void> setReadBank(bool value) =>
      HomeWidget.saveWidgetData<String>(keyReadBank, value ? '1' : '0');

  static Future<bool> readBankActive() async =>
      await HomeWidget.getWidgetData<String>(keyReadBank) == '1';

  /// Pending transaction candidates are logged, or `null` if none exist.
  ///
  /// [id] is the marker that the notification tap carries; without it being used
  /// oldest candidate. Captured candidates are removed from the queue, so
  /// one notification only generates one bid, while another bid
  /// still available.
  static Future<CandidateBank?> candidateBankWaiting({String? id}) async {
    try {
      final raw = await HomeWidget.getWidgetData<String>(keyCandidateBank);
      if (raw == null || raw.isEmpty) return null;

      final option = fetchCandidateBank(raw, id: id);
      if (option == null) return null;

      await HomeWidget.saveWidgetData<String>(
        keyCandidateBank,
        option.remaining.isEmpty ? null : option.remaining,
      );
      return CandidateBank.fromJson(option.content);
    } on Object {
      return null;
    }
  }

  /// Used when the application is opened from a button on the widget.
  static Future<Uri?> launchStart() =>
      HomeWidget.initiallyLaunchedFromHomeWidget();

  /// Tap on the widget when the app is already running.
  static Stream<Uri?> get knock => HomeWidget.widgetClicked;

  /// Follow the debugging mode switch so the Android side knows where to log.
  static Future<void> setDebugActive(bool value) =>
      HomeWidget.saveWidgetData<String>(keyDebugActive, value ? '1' : '0');

  /// Retrieves Android activity logs and then clears them.
  ///
  /// Only contains the bank label and interpretation results, without amount value or message content.
  static Future<List<String>> fetchLogBank() async {
    try {
      final raw = await HomeWidget.getWidgetData<String>(keyLogBank);
      if (raw == null || raw.isEmpty) return const [];
      await HomeWidget.saveWidgetData<String>(keyLogBank, null);
      return raw.split('\n').where((row) => row.trim().isNotEmpty).toList();
    } on Object {
      return const [];
    }
  }

  /// Installation nonce, or `null` if the widget has never been drawn.
  static Future<String?> nonceAction() async {
    try {
      final value = await HomeWidget.getWidgetData<String>(keyNonceAction);
      if (value == null || value.isEmpty) return null;
      return value;
    } on Object {
      return null;
    }
  }

  /// Actions that have been read from storage but not yet executed.
  ///
  /// Stored in memory so that widget taps are not lost during application
  /// got locked midway: the application framework was discarded on lock,
  /// then reshaped once the PIN is correct and reads the same action.
  static String? _actionDelayed;

  /// The ID of the bank candidate who took part in the last action is then left blank.
  static Future<String?> candidateWaitingId() async {
    try {
      final id = await HomeWidget.getWidgetData<String>(keyActionCandidate);
      if (id == null || id.isEmpty) return null;
      await HomeWidget.saveWidgetData<String>(keyActionCandidate, null);
      return id;
    } on Object {
      return null;
    }
  }

  /// Actions waiting to be performed, or `null` if none exist.
  ///
  /// Bookmarks in storage are cleared the first time they are read, so one
  /// tapping only opens one form even though the application process is also turned off.
  static Future<String?> actionWaiting() async {
    _actionDelayed ??= await _readActionFromStorage();
    return _actionDelayed;
  }

  /// Mark actions as done so they are not repeated.
  static void finishAction() => _actionDelayed = null;

  static Future<String?> _readActionFromStorage() async {
    try {
      final action = await HomeWidget.getWidgetData<String>(keyAction);
      if (action == null || action.isEmpty) return null;
      await HomeWidget.saveWidgetData<String>(keyAction, null);
      return action;
    } on Object {
      return null;
    }
  }
}

/// `true` if [uri] comes from this installation's PendingIntent widget.
///
/// `MainActivity` is exported, so other apps can send `acisku://add`
/// or `acisku://record-bank` with the action read by the `home_widget` plugin.
/// Android side already rejects URIs without nonce for channel `w_action`; channel
/// This navigation uses the same rules so that there is no second door.
bool actionWidgetSah(Uri? uri, String? nonce) {
  if (uri == null || nonce == null || nonce.isEmpty) return false;
  if (uri.scheme != 'acisku') return false;
  return uri.queryParameters['n'] == nonce;
}

/// Selects one candidate bank from [raw] and returns the rest.
///
/// [raw] is a JSON array written `BankNotificationService`; old format
/// (one object without an id) is still accepted. Returns `null` if not present
/// suitable candidate. Separated from plugins so the queue can be tested.
({String content, String remaining})? fetchCandidateBank(
  String raw, {
  String? id,
}) {
  try {
    final data = jsonDecode(raw);
    if (data is Map) {
      return id == null ? (content: jsonEncode(data), remaining: '') : null;
    }
    if (data is! List) return null;

    final list = [
      for (final entry in data)
        if (entry is Map) Map<String, dynamic>.from(entry),
    ];
    if (list.isEmpty) return null;

    var index = 0;
    if (id != null) {
      index = list.indexWhere((entry) => entry['id'] == id);
      if (index < 0) return null;
    }

    final selected = list.removeAt(index);
    return (content: jsonEncode(selected), remaining: jsonEncode(list));
  } on FormatException {
    return null;
  }
}
