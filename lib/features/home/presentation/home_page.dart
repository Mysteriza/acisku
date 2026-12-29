import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../goals/presentation/target_funds.dart';
import '../../search/presentation/search_page.dart';
import '../../settings/presentation/backup_actions.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../../transactions/presentation/history_page.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../../wallets/presentation/wallet_sheet.dart';
import 'balance_carousel.dart';

/// Home: stack of card balances, savings targets, and selected day's transactions.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  DateTime _day = DateTime.now();
  bool _hide = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadHide());
  }

  /// The nominal hide option persists between sessions. Without this, every
  /// When the application is opened, the balance is visible again even though it was previously hidden.
  Future<void> _loadHide() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final hide = await repo.balanceHidden();
    if (!mounted) return;
    setState(() => _hide = hide);
  }

  Future<void> _toggleHide() async {
    final fresh = !_hide;
    setState(() => _hide = fresh);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBalanceHidden(fresh);
  }

  void _slideDay(int delta) {
    final fresh = _day.add(Duration(days: delta));
    if (fresh.isAfter(DateTime.now())) return;
    setState(() => _day = fresh);
  }

  Future<void> _open(Widget page, String name) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: name),
      builder: (_) => page,
    ),
  );

  /// The first card is always the total balance, followed by each wallet in order.
  ///
  /// Wallets no longer have a separate list at the bottom: everything lives inside
  /// same deck of cards.
  List<BalanceCardData> _composeCard(BuildContext context) {
    final themeData = Theme.of(context);
    final wallet = ref.watch(walletActiveProvider).value ?? const [];
    final balance = ref.watch(balanceWalletProvider).value ?? const [];
    final summary = ref.watch(summaryDayProvider(_day)).value;

    final map = {for (final s in balance) s.walletId: s.balance};
    final total = ref.watch(totalBalanceProvider);
    final includeTargets = ref.watch(includeTargetsInTotalProvider);

    return [
      BalanceCardData(
        title: 'Total Saldo',
        amount: total,
        color: themeData.colorScheme.primary,
        icon: 'wallet',
        description: includeTargets ? 'Dompet + tabungan' : 'Seluruh dompet',
        detailLeft: 'Masuk ${formatRupiah(summary?.inflow ?? 0)}',
        detailRight: 'Keluar ${formatRupiah(summary?.outflow ?? 0)}',
        // Today's in/out numbers are displayed as a badge: user
        // read it as fast as the main nominal, so it shouldn't be a small text.
        highlightDetail: true,
      ),
      for (final d in wallet)
        BalanceCardData(
          id: d.id,
          title: d.name,
          amount: map[d.id] ?? d.initialBalance,
          color: Color(d.color),
          icon: d.icon,
          // Wallet card is a wallet change shortcut: name, balance, icon, color.
          onTap: () => showFormWallet(
            context,
            start: d,
            balanceMomentThis: map[d.id] ?? d.initialBalance,
          ),
          // Wallet type fill in the description line below the nominal amount; card
          // The wallet doesn't have a badge like the Total Balance card.
          description: labelType(d.type),
        ),
    ];
  }

  /// Home Header: brand and live date/time on the left, search on the right.
  ///
  /// The search button sits on its own trailing edge instead of squeezing
  /// between the title and the date, so both sides keep the same outer padding
  /// and the 48 dp touch target stays centered with the two-line left block.
  Widget _head(ThemeData themeData) {
    final now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.sm, Spacing.lg, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Acisku',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: themeData.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.xs),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Spacing.sm,
                  runSpacing: Spacing.xs,
                  children: [
                    Text(
                      '${formatDateShort(now)} ${now.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: themeData.textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    // The seconds are also displayed so that the clock looks alive.
                    const _HourRunning(),
                    const _BadgeOffline(),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: Spacing.md),
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Cari'),
                builder: (_) => const SearchPage(),
              ),
            ),
            tooltip: 'Cari',
            icon: const Icon(Icons.search, size: 22),
            style: IconButton.styleFrom(
              backgroundColor: themeData.colorScheme.surfaceContainerLow,
              foregroundColor: themeData.colorScheme.onSurface,
              side: BorderSide(color: themeData.colorScheme.outline),
              minimumSize: const Size(Spacing.targetTouch, Spacing.targetTouch),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Radii.control),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Stack of balance cards.
  Widget _card(BuildContext context, double heightCard) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.lg, Spacing.lg, 0),
      child: BalanceCarousel(
        card: _composeCard(context),
        heightCard: heightCard,
        hidden: _hide,
        onToggleHide: _toggleHide,
      ),
    );
  }

  /// List of targets and transactions. It can scroll itself, and drag it down
  /// means request a manual backup to the cloud.
  Widget _list() {
    final themeData = Theme.of(context);
    final availableWallet =
        (ref.watch(walletActiveProvider).value ?? const <Wallet>[]).isNotEmpty;

    return RefreshIndicator(
      onRefresh: () async {
        await backupManual(context, ref);
      },
      child: ListView(
        // Lists that are short in content can still be withdrawn.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.xl,
          Spacing.lg,
          // Extra space for the last card to scroll past the button
          // middle, not stopping below it.
          Spacing.xxl + 64,
        ),
        children: [
          // Without a wallet, there is nothing to note. The homepage says that
          // here along with the solution, instead of displaying IDR 0 without
          // explanation.
          if (!availableWallet) ...[
            EmptySection(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Belum ada dompet',
              description: 'Dompet dipakai untuk mencatat ke mana uang masuk dan keluar.',
              action: 'Buat dompet',
              onAction: () => showFormWallet(context),
            ),
            const SizedBox(height: Spacing.lg),
          ],
          // Today's activity comes first: it's the one that opens repeatedly.
          // The savings target remains below it, not in the way of the list.
          HeadSection(
            title: _day.isSameDayAs(DateTime.now())
                ? 'Transaksi Hari Ini'
                : labelDay(_day),
            action: 'Lihat semua',
            onAction: () => _open(const HistoryPage(), 'Riwayat'),
          ),
          Row(
            children: [
              IconButton(
                onPressed: () => _slideDay(-1),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Hari sebelumnya',
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: Text(
                  formatDateShort(_day),
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.labelMedium,
                ),
              ),
              IconButton(
                onPressed: _day.isBefore(DateTime.now())
                    ? () => _slideDay(1)
                    : null,
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Hari berikutnya',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          _ListTransaction(day: _day, hidden: _hide),
          const SizedBox(height: Spacing.xl),
          HeadSection(
            title: 'Target Tabungan',
            action: 'Kelola',
            onAction: () => _open(const GoalFormPage(), 'Target tabungan'),
          ),
          const _ListTarget(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, limit) {
            // The horizontal homepage (phone rotated) only has ~360 dp high. Card
            // and the list is stacked vertically so the list doesn't take up space
            // at all, so in this mode the two are placed side by side.
            final horizontal =
                limit.maxWidth > limit.maxHeight && limit.maxHeight < 560;

            // The height of the card is set because the content is in the form of accompanying text
            // enlarges according to the device's letter scale. Without this adjustment,
            // card contents overflow at 1.5× and 2× scale (10 and 48 dp).
            // The upper limit is 1.35 so the cards don't take up the entire screen.
            final factorText = MediaQuery.textScalerOf(context)
                .scale(1.0)
                .clamp(1.0, 1.35);

            if (horizontal) {
              final widthLeft = (limit.maxWidth * 0.46).clamp(280.0, 460.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: widthLeft,
                    child: Column(
                      children: [
                        _head(themeData),
                        _card(context, 132 * factorText),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: _list()),
                ],
              );
            }

            // On the short screen the cards also shrink so that the list remains visible
            // space to scroll.
            final heightCard =
                (limit.maxHeight * 0.30).clamp(128.0, 178.0) * factorText;
            return Column(
              children: [
                _head(themeData),
                _card(context, heightCard),
                Expanded(child: _list()),
              ],
            );
          },
        ),
      ),
    );
  }
}

extension on DateTime {
  bool isSameDayAs(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}

/// Savings targets on Home: a row of compact cards that slide to the side.
///
/// Three vertically stacked cards take up the height of the screen and push
/// today's transactions down. The horizontal series contains all targets without
/// lengthens the Porch, and only takes up one row high.
class _ListTarget extends ConsumerWidget {
  const _ListTarget();

  /// The width of one card follows the screen so that the next card remains visible,
  /// so it is clear that the series can be shifted.
  double _widthCard(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * 0.72).clamp(230.0, 320.0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeData = Theme.of(context);
    final target = ref.watch(targetProvider);
    final progress = ref.watch(progressTargetProvider);

    return target.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return const EmptySection(
            icon: Icons.savings_outlined,
            title: 'Belum ada target tabungan',
          );
        }

        final map = {
          for (final p in progress.value ?? const <GoalProgress>[])
            p.goalId: p.collected,
        };
        final width = _widthCard(context);
        const visibleLimit = 5;
        final visible = list.take(visibleLimit).toList();
        final hiddenCount = list.length - visible.length;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0) const SizedBox(width: Spacing.sm),
                SizedBox(
                  width: width,
                  child: Reveal(
                    index: i,
                    child: _CardTarget(
                      target: visible[i],
                      collected: map[visible[i].id] ?? 0,
                      onTap: () => showFundTarget(
                        context,
                        visible[i],
                        collected: map[visible[i].id] ?? 0,
                      ),
                    ),
                  ),
                ),
              ],
              if (hiddenCount > 0) ...[
                const SizedBox(width: Spacing.sm),
                SizedBox(
                  width: 156,
                  child: SoftCard(
                    padding: const EdgeInsets.all(Spacing.md),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'Target tabungan'),
                        builder: (_) => const GoalFormPage(),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.savings_outlined,
                          size: 22,
                          color: themeData.colorScheme.primary,
                        ),
                        const SizedBox(height: Spacing.sm),
                        Text(
                          'Lihat semua target',
                          style: themeData.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$hiddenCount target lainnya',
                          style: themeData.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One target card in the Home series.
class _CardTarget extends StatelessWidget {
  const _CardTarget({
    required this.target,
    required this.collected,
    required this.onTap,
  });

  final SavingsGoal target;
  final int collected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final percent = target.targetAmount <= 0
        ? 0.0
        : (collected / target.targetAmount).clamp(0.0, 1.0);
    final availableFund = collected > 0;

    return SoftCard(
      padding: const EdgeInsets.all(Spacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: themeData.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(Radii.small),
                ),
                child: Icon(
                  iconFrom(target.icon),
                  size: 18,
                  color: themeData.colorScheme.primary,
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      target.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: themeData.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      availableFund
                          ? '${(percent * 100).round()}% terkumpul'
                          : 'Belum ada dana',
                      style: themeData.textTheme.bodySmall?.copyWith(
                        color: availableFund
                            ? themeData.colorScheme.primary
                            : themeData.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.xs),
              Icon(
                Icons.add_circle_outline,
                size: 18,
                color: themeData.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          SmoothProgressBar(value: percent, minHeight: 6),
          const SizedBox(height: Spacing.xs),
          Text(
            '${formatRupiah(collected)} dari '
            '${formatRupiah(target.targetAmount)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: themeData.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ListTransaction extends ConsumerWidget {
  const _ListTransaction({required this.day, required this.hidden});

  final DateTime day;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transaction = ref.watch(transactionDayProvider(day));

    return transaction.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(Spacing.lg),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const Text('Transaksi tidak dapat dimuat.'),
      data: (row) {
        // The balance adjustment line is not a cash flow. It's still in History,
        // but the Homepage displays money in/out for that day only so that
        // the register and the In/Out badge on the balance card do not conflict.
        final kas = [
          for (final b in row)
            if (b.transaction.source != TransactionSource.adjustment) b,
        ];
        if (kas.isEmpty) {
          return const EmptySection(
            icon: Icons.receipt_long_outlined,
            title: 'Belum ada transaksi',
          );
        }
        if (hidden) {
          return SoftCard(
            child: Text(
              'Nominal disembunyikan.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        }

        const visibleLimit = 5;
        final visible = kas.take(visibleLimit).toList();
        final hiddenCount = kas.length - visible.length;

        return Column(
          children: [
            for (final (index, b) in visible.indexed)
              Reveal(
                index: index,
                child: TransactionTile(
                  row: b,
                  // The line on Home also opens the change form, the same as in
                  // History. Without this the line appears to be compressible but silent.
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AddTransactionPage(transactionId: b.transaction.id),
                      fullscreenDialog: true,
                    ),
                  ),
                ),
              ),
            if (hiddenCount > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'Riwayat'),
                      builder: (_) => const HistoryPage(),
                    ),
                  ),
                  child: Text('Lihat semua ${kas.length} transaksi'),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The running clock (hours:minutes:seconds) next to the date.
///
/// Split into its own widget so that only this part is rebuilt
/// every second, not the entire Homepage.
class _HourRunning extends StatefulWidget {
  const _HourRunning();

  @override
  State<_HourRunning> createState() => _HourRunningState();
}

class _HourRunningState extends State<_HourRunning> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Just minutes: the ticking seconds each trigger a continuous repaint
    // without adding any useful information to the Home page.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String dua(int value) => value.toString().padLeft(2, '0');

    return Text(
      '${dua(_now.hour)}:${dua(_now.minute)}',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }
}

/// A small indicator when the device is not connected to the internet.
///
/// The app remains fully functional locally; This badge explains why
/// automatic backup is paused. Disappears on its own once connection returns.
class _BadgeOffline extends ConsumerWidget {
  const _BadgeOffline();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(connectionProvider);
    final themeData = Theme.of(context);

    return ValueListenableBuilder<bool>(
      valueListenable: connection.online,
      builder: (_, online, _) {
        if (online) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(left: Spacing.xs),
          child: Tooltip(
            message: 'Offline, cadangan otomatis dijeda sampai online',
            child: Icon(
              Icons.cloud_off_outlined,
              size: 15,
              color: themeData.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }
}
