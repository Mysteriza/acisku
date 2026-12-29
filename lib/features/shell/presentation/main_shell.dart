import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/auto_backup.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/notifications/notification_service.dart';
import '../../../services/widget_bridge/home_widget_service.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../assistant/presentation/assistant_page.dart';
import '../../home/presentation/home_page.dart';
import '../../reports/presentation/reports_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../../transactions/presentation/add_transaction_page.dart';

/// Bottom frame: Home, Assistant, Add, Reports, Settings.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _ShellPrimaryState();
}

class _ShellPrimaryState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  /// The diameter of the increase button and the distance it decreases from the top edge of the bar. This figure
  /// Also used is a navigation notch, so the curve always fits.
  static const double _sizeButton = AddButton.diameter;
  static const double _downButton = AddButton.down;
  static const double _marginNotch = AddButton.marginNotch;

  int _index = 0;
  bool _formOpen = false;
  StreamSubscription<Uri?>? _knockWidget;
  StreamSubscription<String>? _knockNotification;

  /// Also used in `dispose`, so saved as a field.
  late final ConnectionService _connection = ref.read(connectionProvider);

  BackupAutomatically? _backup;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _installKnockWidget();
    _knockNotification = NotificationService.knock.listen((action) {
      if (action == NotificationService.actionAdd) unawaited(_openAdd());
    });
    unawaited(_refreshWidget());
    // Automatic backup attaches to database changes, connectivity, and
    // lifecycle; it never runs behind the lock because MainShell only exists
    // after the lock screen is bypassed.
    _backup = ref.read(backupAutomaticallyProvider);
    unawaited(_backup!.start());
    // Newly opened apps from widgets or from reminders should be immediate
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_checkActionWidget());
        unawaited(_checkActionNotificationReady());
        unawaited(_recordLogBank());
      }
    });
  }

  @override
  void dispose() {
    _backup?.stop();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_knockWidget?.cancel());
    unawaited(_knockNotification?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _connection.refresh();
      unawaited(_refreshWidget());
      // Tapping the widget when the app is already running only gets here past
      // action flag: the activity receives a new intent, not a Dart flow.
      unawaited(_checkActionWidget());
      unawaited(_checkActionNotificationReady());
      unawaited(_recordLogBank());
      final backup = _backup;
      if (backup != null) unawaited(backup.resume());
      return;
    }

    // Abandoned applications: the last way to save data before processing
    // user turned off. Android does not guarantee that code will ever run
    // forced closure, so this is an additional opportunity, not a guarantee.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final backup = _backup;
      if (backup != null) unawaited(backup.flush());
    }
  }

  /// Copies activity logs created on the Android side when the app is not
  /// runs (bank notification reader) to `debug.log`.
  Future<void> _recordLogBank() async {
    final row = await HomeWidgetService.fetchLogBank();
    if (row.isNotEmpty) {
      AppLog.instance.info(
        AppLogArea.bank,
        'notification_logs_received',
        fields: {'count': row.length},
      );
    }
  }

  /// The number on the home screen widget is not the critical path: failure to update
  /// simply make the widget display the last number stored.
  Future<void> _refreshWidget() async {
    try {
      await syncWidget(ref);
    } on Object {
      return;
    }
  }

  Future<void> _installKnockWidget() async {
    _knockWidget = HomeWidgetService.knock.listen(_handleitUri);
    final uri = await HomeWidgetService.launchStart();
    if (uri != null) _handleitUri(uri);
  }

  /// Carry out actions entrusted by widgets or bank notifications.
  ///
  /// The "Record Transaction" button in the widget should open the form directly, right
  /// Home. Action markers are used as intents that launch activities
  /// Dart can't read it while the app is still locked.
  Future<void> _checkActionWidget() async {
    final action = await HomeWidgetService.actionWaiting();
    if (!mounted) return;

    if (action == HomeWidgetService.actionAdd) {
      HomeWidgetService.finishAction();
      unawaited(_openAdd());
      return;
    }

    if (action == HomeWidgetService.actionRecordBank) {
      HomeWidgetService.finishAction();
      final id = await HomeWidgetService.candidateWaitingId();
      if (!mounted) return;
      unawaited(_openRecordBank(id));
    }
  }

  /// Tapping reminders goes directly to the notes form, not Home.
  ///
  /// The framework only lives once the app is open, so tap that
  /// comes when locked keeps waiting until PIN is correct — not unlock
  /// form behind the lock screen.
  Future<void> _checkActionNotificationReady() async {
    try {
      await NotificationService().prepare();
    } on Object {
      return;
    }
    if (!mounted) return;
    final action = NotificationService.actionWaiting();
    if (action == null) return;
    NotificationService.finishAction();
    if (action == NotificationService.actionAdd) unawaited(_openAdd());
  }

  /// Only URIs that are known **and** carry the installation nonce are served.
  ///
  /// `MainActivity` is exported, so the URI can come from another application via
  /// action read by plugin `home_widget`. No nonce check, path
  /// This is the second unguarded door `WidgetAction`.
  Future<void> _handleitUri(Uri? uri) async {
    if (uri == null || !mounted) return;
    final nonce = await HomeWidgetService.nonceAction();
    if (!mounted || !actionWidgetSah(uri, nonce)) return;
    if (uri.host == 'add') {
      unawaited(_openAdd());
    } else if (uri.host == 'record-bank') {
      unawaited(_openRecordBank());
    }
  }

  /// Open the completed form from the bank notification.
  ///
  /// The wallet is matched to the name of the sending bank; if nothing matches,
  /// the form remains open and the user chooses his own wallet.
  ///
  /// There is only one candidate: once used, an action marker is left behind
  /// (e.g. intents that are resent when the activity resumes) are not allowed
  /// opens a blank form.
  Future<void> _openRecordBank([String? id]) async {
    if (_formOpen || !mounted) return;

    final candidate = await HomeWidgetService.candidateBankWaiting(id: id);
    if (!mounted || candidate == null) return;

    final repo = await ref.read(walletRepositoryProvider.future);
    final wallet = await repo.watchActive().first;
    if (!mounted) return;

    final walletId = candidate.walletSuitable(wallet);
    // Nominals are not logged: normal file debug.log.
    AppLog.instance.info(
      AppLogArea.bank,
      'candidate_prepared',
      fields: {
        'provider': candidate.app,
        'type': candidate.type,
        'result': walletId == null ? 'unmatched' : 'matched',
      },
    );

    unawaited(
      _openAdd(
        prefix: PrefixTransaction(
          amount: candidate.amount,
          type: candidate.type,
          walletId: walletId,
          note: candidate.counterparty,
          doubtful: candidate.doubtful,
        ),
      ),
    );
  }

  /// The middle button immediately opens the transaction recording form.
  ///
  /// Previously this button only brought up the options sheet (manual/voice/
  /// transfer). The sheet adds one tap without adding capabilities:
  /// Voice input is already in the form, and transfer has its own button on
  /// sexy wallet Home.
  Future<void> _openAdd({PrefixTransaction? prefix}) async {
    if (_formOpen || !mounted) return;

    _formOpen = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: prefix == null ? 'Tambah Transaksi' : 'Catat dari bank',
        ),
        builder: (_) => AddTransactionPage(prefix: prefix),
        fullscreenDialog: true,
      ),
    );
    _formOpen = false;
    if (mounted) unawaited(_refreshWidget());
  }

  /// Handles Android back button.
  ///
  /// The rules: go back to Home first if you're on another tab; on Home
  /// the app only exits after the user confirms.
  Future<void> _handleitBack() async {
    if (_index != 0) {
      setState(() => _index = 0);
      return;
    }

    final outflow = await confirmSimple(
      context,
      title: 'Keluar dari Acisku?',
      labelYa: 'Keluar',
      destructive: false,
      icon: Icons.logout_rounded,
    );
    if (!outflow) return;

    // Before app closes: flush unsent backup. Timed so the Exit button
    // doesn't feel like it's hanging; pending work is retried on next open.
    final backup = _backup;
    if (backup != null) {
      await backup.flush().timeout(
        const Duration(seconds: 5),
        onTimeout: () => false,
      );
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    // The note button is always on Home. Other tabs don't use it; don't
    // relies on viewInsets for the remaining height of the new keyboard
    // closed can make the buttons disappear momentarily while the screen rebuilds.
    final buttonVisible = _index == 0;

    return PopScope(
      // This route is never closed by the system directly; every pressure
      // the back button is redirected via [_handleBack].
      canPop: false,
      onPopInvokedWithResult: (alreadyPop, _) {
        if (alreadyPop) return;
        unawaited(_handleitBack());
      },
      child: Scaffold(
        body: ContentWidth(
          max: 720,
          child: IndexedStack(
            index: _index,
            children: const [
              HomePage(),
              AssistantPage(),
              ReportsPage(),
              SettingsPage(),
            ],
          ),
        ),
        // When the keyboard opens, the navigation bar rises and the add button appears
        // will cover the input field being typed (e.g. Assistant chat).
        // The buttons are hidden so that typing is not affected.
        // The note button is only relevant in Home and Reports. In Assistant and
        // This button setting serves no purpose and obscures the contents of the list.
        floatingActionButton: buttonVisible
            ? Transform.translate(
                // The button is slid down without changing its docking point; notch
                // Navigation uses the same numbers to go down.
                offset: const Offset(0, _downButton),
                child: SizedBox(
                  width: _sizeButton,
                  height: _sizeButton,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.86, end: 1),
                    duration: motionDuration(context, Motion.standard),
                    curve: Curves.easeOutCubic,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: FloatingActionButton(
                      onPressed: _openAdd,
                      tooltip: 'Catat transaksi',
                      backgroundColor: themeData.colorScheme.primary,
                      foregroundColor: themeData.colorScheme.onPrimary,
                      elevation: 3,
                      shape: const CircleBorder(),
                      child: const Icon(Icons.add, size: 32),
                    ),
                  ),
                ),
              )
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: BottomAppBar(
          // The notch is only useful if the button is present; no button, bar returns
          // be square so that there are no empty curves.
          shape: buttonVisible
              ? const ButtonNotch(
                  radius: _sizeButton / 2,
                  down: _downButton,
                  margin: _marginNotch,
                )
              : null,
          elevation: 0,
          // Solid color. The previous version of the pill hangs above `extendBody`,
          // so that the content is visible through the navigation bar.
          color: themeData.colorScheme.surfaceContainerHigh,
          padding: EdgeInsets.zero,
          height: 68,
          child: Row(
            children: [
              _ItemNav(
                icon: Icons.home_outlined,
                iconActive: Icons.home,
                label: 'Beranda',
                active: _index == 0,
                onTap: () => setState(() => _index = 0),
              ),
              _ItemNav(
                icon: Icons.auto_awesome_outlined,
                iconActive: Icons.auto_awesome,
                label: 'Asisten',
                active: _index == 1,
                onTap: () => setState(() => _index = 1),
              ),
              // The center space follows the width of the button plus the notch.
              const SizedBox(width: _sizeButton + _marginNotch),
              _ItemNav(
                icon: Icons.bar_chart_outlined,
                iconActive: Icons.bar_chart,
                label: 'Laporan',
                active: _index == 2,
                onTap: () => setState(() => _index = 2),
              ),
              _ItemNav(
                icon: Icons.settings_outlined,
                iconActive: Icons.settings,
                label: 'Pengaturan',
                active: _index == 3,
                onTap: () => setState(() => _index = 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemNav extends StatelessWidget {
  const _ItemNav({
    required this.icon,
    required this.iconActive,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final IconData iconActive;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = active
        ? themeData.colorScheme.primary
        : themeData.colorScheme.onSurfaceVariant;

    // Text scale is locked: navigation labels only have one narrow line, and
    // system text enlargement makes "Settings" truncated.
    return Expanded(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.0,
        child: InkResponse(
          onTap: onTap,
          radius: 32,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: motionDuration(context, Motion.chip),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.86,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Icon(
                  active ? iconActive : icon,
                  key: ValueKey(active),
                  size: 22,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: motionDuration(context, Motion.chip),
                  curve: Curves.easeOut,
                  style:
                      themeData.textTheme.labelMedium?.copyWith(
                        color: color,
                        fontSize: 11,
                      ) ??
                      TextStyle(color: color, fontSize: 11),
                  child: Text(label, maxLines: 1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
