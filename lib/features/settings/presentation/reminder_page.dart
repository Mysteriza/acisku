import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/debug/app_log.dart';
import '../../../core/providers.dart';
import '../../../core/settings/reminder.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../services/notifications/notification_service.dart';

/// Daily reminder: registration is free, each entry has its own time and message.
class ReminderPage extends ConsumerStatefulWidget {
  const ReminderPage({super.key});

  @override
  ConsumerState<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends ConsumerState<ReminderPage>
    with WidgetsBindingObserver {
  final _service = NotificationService();

  List<Reminder> _list = const [];
  bool _load = false;

  bool _summaryActive = false;
  int _summaryHour = 21;
  int _summaryMinute = 0;

  /// Android allows precision schedules. If `false`, the reminder is still generated
  /// but may be delayed up to one hour (the official behavior of the alarm is imprecise),
  /// so the user is notified and offered a button to activate it.
  bool _precision = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Checked again every time this screen goes back to the front — including after
  /// user gives permission on "Alarms & reminders" screen. This step is what
  /// requested Android documentation (`onResume`) so that the schedule can be prepared immediately
  /// repeat with precision mode once the permission is there.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_checkPrecision());
  }

  Future<void> _checkPrecision() async {
    // Before the list finishes loading, `_daftar` is still empty. Reorder
    // a schedule with an empty list will cancel all user reminders.
    if (!_load) return;

    final ok = await _service.canScheduleExact();
    final changed = ok != _precision;

    // Schedules are reordered in advance, without waiting for UI: on return from
    // permission screen, the app can be locked and this page has been discarded.
    if (changed && ok) await _service.scheduleitList(_list);

    if (!mounted) return;
    setState(() => _precision = ok);
  }

  Future<void> _fetch() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final list = await repo.reminderList();
    final summary = await repo.summaryNightActive();
    final timeSummary = await repo.summaryNightTime();
    final ok = await _service.canScheduleExact();
    if (!mounted) return;
    setState(() {
      _list = list;
      _summaryActive = summary;
      _summaryHour = timeSummary.hour;
      _summaryMinute = timeSummary.minute;
      _precision = ok;
      _load = true;
    });
  }

  Future<void> _setSummaryActive(bool value) async {
    if (value) {
      await _service.requestPermission();
      await _service.requestPermissionPrecision();
    }
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setSummaryNightActive(value);
    await _scheduleitSummary();
    if (!mounted) return;
    setState(() => _summaryActive = value);
    AppLog.instance.info(
      AppLogArea.settings,
      'nightly_summary_changed',
      fields: {'active': value},
    );
  }

  Future<void> _selectHourSummary() async {
    final select = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _summaryHour, minute: _summaryMinute),
    );
    if (select == null) return;

    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setSummaryNightTime(select.hour, select.minute);
    await _scheduleitSummary();
    if (!mounted) return;
    setState(() {
      _summaryHour = select.hour;
      _summaryMinute = select.minute;
    });
  }

  /// Reorder summary with latest balance.
  Future<void> _scheduleitSummary() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    if (!await repo.summaryNightActive()) {
      await _service.cancelSummaryNight();
      return;
    }
    final components = await readComponentsBalance(ref);
    final time = await repo.summaryNightTime();
    await _service.scheduleNightlySummary(
      hour: time.hour,
      minute: time.minute,
      balance: components,
    );
  }

  static String _timeText(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Save a list and then reorder all notifications.
  Future<void> _save(List<Reminder> fresh) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    if (fresh.any((p) => p.active)) {
      await _service.requestPermission();
      // Precision alarm permission is requested first, so that a schedule is created
      // the bottom is immediately precise — not repaired later.
      await _service.requestPermissionPrecision();
    }

    await repo.setReminderList(fresh);
    AppLog.instance.info(
      AppLogArea.settings,
      'reminder_saved',
      fields: {
        'count': fresh.length,
        'active': fresh.where((p) => p.active).length,
      },
    );
    await _service.scheduleitList(fresh);

    final ok = await _service.canScheduleExact();
    if (!mounted) return;
    setState(() {
      _list = fresh;
      _precision = ok;
    });
  }

  /// Opens Android's "Alarms & reminders" screen.
  ///
  /// Here's Android's official move for special permissions: explain why, then
  /// take users to the permissions screen; the results are checked once the user returns.
  Future<void> _activatePrecision() async {
    await _service.requestPermissionPrecision();
    await _checkPrecision();
  }

  Future<void> _openForm([Reminder? start]) async {
    final results = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(top: false, child: _SheetReminder(start: start)),
    );
    if (results == null) return;

    // String means the id you want to delete.
    if (results is String) {
      await _save([
        for (final p in _list)
          if (p.id != results) p,
      ]);
      return;
    }

    if (results is Reminder) {
      final available = _list.any((p) => p.id == results.id);
      await _save(
        available
            ? [
                for (final p in _list)
                  if (p.id == results.id) results else p,
              ]
            : [..._list, results],
      );
    }
  }

  String _hour(Reminder p) =>
      '${p.hour.toString().padLeft(2, '0')}.'
      '${p.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        tooltip: 'Tambah pengingat',
        child: const Icon(Icons.add),
      ),
      body: !_load
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.lg,
                Spacing.lg,
                Spacing.xxl + 64,
              ),
              children: [
                Text(
                  'Setiap pengingat muncul sebagai notifikasi harian pada '
                  'jamnya sendiri.',
                  style: themeData.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _summaryActive,
                        onChanged: _setSummaryActive,
                        secondary: const Icon(Icons.nights_stay_outlined),
                        title: const Text('Ringkasan saldo'),
                        subtitle: const Text(
                          'Sisa saldo tiap dompet dan totalnya, dikirim pada '
                          'jam yang dipilih.',
                        ),
                      ),
                      if (_summaryActive) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const SizedBox(width: 24),
                          title: const Text('Jam kirim'),
                          trailing: Text(
                            _timeText(_summaryHour, _summaryMinute),
                            style: themeData.textTheme.labelLarge,
                          ),
                          onTap: _selectHourSummary,
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_precision) ...[
                  const SizedBox(height: Spacing.md),
                  _WarningPrecision(onActivate: _activatePrecision),
                ],
                const SizedBox(height: Spacing.md),
                if (_list.isEmpty)
                  EmptySection(
                    icon: Icons.alarm_outlined,
                    title: 'Belum ada pengingat',
                    description: 'Tambahkan lewat tombol + di kanan bawah.',
                  )
                else
                  for (final p in _list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Spacing.sm),
                      child: SoftCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: Icon(
                            p.active ? Icons.alarm_on : Icons.alarm_off,
                            color: p.active
                                ? themeData.colorScheme.primary
                                : themeData.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(_hour(p)),
                          subtitle: Text(
                            p.message.isEmpty
                                ? 'Sudah catat pengeluaran hari ini?'
                                : p.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _openForm(p),
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

/// Notification that the reminder cannot sound on time.
///
/// Android 14 and above does not grant "Alarms & reminders" permission automatically.
/// Without that permission, inaccurate alarms can be delayed up to an hour, so
/// users are notified and offered a way to activate it — no
/// left thinking the reminder was broken.
class _WarningPrecision extends StatelessWidget {
  const _WarningPrecision({required this.onActivate});

  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return SoftCard(
      color: themeData.colorScheme.errorContainer,
      line: themeData.colorScheme.error.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.alarm_off,
                size: 18,
                color: themeData.colorScheme.onErrorContainer,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  'Pengingat bisa terlambat',
                  style: themeData.textTheme.labelLarge?.copyWith(
                    color: themeData.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            'Acisku belum diizinkan menyetel alarm presisi, jadi Android boleh '
            'menundanya sampai satu jam. Izinkan lewat "Alarm & pengingat".',
            style: themeData.textTheme.bodySmall?.copyWith(
              color: themeData.colorScheme.onErrorContainer,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onActivate,
              style: TextButton.styleFrom(
                foregroundColor: themeData.colorScheme.onErrorContainer,
              ),
              child: const Text('Izinkan'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Add/change one reminder form.
///
/// Returns [Reminder] save result, `String` contains the desired id
/// deleted, or `null` if cancelled.
class _SheetReminder extends StatefulWidget {
  const _SheetReminder({this.start});

  final Reminder? start;

  @override
  State<_SheetReminder> createState() => _SheetReminderState();
}

class _SheetReminderState extends State<_SheetReminder> {
  late final TextEditingController _message;
  late TimeOfDay _time;
  late bool _active;

  @override
  void initState() {
    super.initState();
    final start = widget.start;
    _message = TextEditingController(text: start?.message ?? '');
    _time = TimeOfDay(hour: start?.hour ?? 20, minute: start?.minute ?? 0);
    _active = start?.active ?? true;
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _save() {
    final text = _message.text.trim();
    Navigator.pop(
      context,
      Reminder(
        id: widget.start?.id ?? const Uuid().v4(),
        hour: _time.hour,
        minute: _time.minute,
        message: text.isEmpty ? 'Sudah catat pengeluaran hari ini?' : text,
        active: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.start == null ? 'Pengingat baru' : 'Ubah pengingat',
              style: themeData.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('Jam'),
              subtitle: Text(_time.format(context)),
              onTap: () async {
                final option = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (option != null) setState(() => _time = option);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Aktif'),
              subtitle: const Text('Matikan agar jadwal ini tidak berbunyi.'),
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            TextField(
              controller: _message,
              maxLength: 120,
              maxLines: 2,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Pesan',
                hintText: 'Sudah catat pengeluaran hari ini?',
              ),
            ),
            const SizedBox(height: Spacing.md),
            FilledButton(onPressed: _save, child: const Text('Simpan')),
            if (widget.start != null)
              TextButton(
                onPressed: () => Navigator.pop(context, widget.start!.id),
                child: Text(
                  'Hapus pengingat',
                  style: TextStyle(color: themeData.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
