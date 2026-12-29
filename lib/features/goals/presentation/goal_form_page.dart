import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../core/widgets/icon_picker.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../data/goal_repository.dart';
import 'target_funds.dart';

/// Manage all savings targets: deposits, withdrawals, history and setup
/// balance. The list is ten pages long so that it remains light despite the target
/// hundreds.
class GoalFormPage extends ConsumerStatefulWidget {
  const GoalFormPage({super.key});

  @override
  ConsumerState<GoalFormPage> createState() => _GoalFormPageState();
}

class _GoalFormPageState extends ConsumerState<GoalFormPage> {
  static const int _perPage = 10;

  int _page = 0;

  Future<void> _openCreate() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const SafeArea(top: false, child: _SheetTarget()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = ref.watch(targetProvider);
    final progress = ref.watch(progressTargetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Target')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        icon: const Icon(Icons.add),
        label: const Text('Target'),
      ),
      body: target.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Target tidak dapat dimuat.')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.lg),
                child: EmptySection(
                  icon: Icons.savings_outlined,
                  title: 'Belum ada target tabungan',
                  description:
                      'Buat target untuk mulai menyisihkan dana dan memantau '
                      'progresnya.',
                  action: 'Buat target',
                  onAction: _openCreate,
                ),
              ),
            );
          }

          final mapTarget = {
            for (final p in progress.value ?? const <GoalProgress>[])
              p.goalId: p.collected,
          };
          final totalCollected = list.fold<int>(
            0,
            (sum, goal) => sum + (mapTarget[goal.id] ?? 0),
          );
          final totalTarget = list.fold<int>(
            0,
            (sum, goal) => sum + goal.targetAmount,
          );
          final achievedCount = list
              .where(
                (goal) =>
                    goal.targetAmount > 0 &&
                    (mapTarget[goal.id] ?? 0) >= goal.targetAmount,
              )
              .length;
          final totalPage = (list.length / _perPage).ceil();
          // The list may shrink (targets are removed) while this page is open.
          final page = _page.clamp(0, totalPage - 1);
          final start = page * _perPage;
          final potong = list.skip(start).take(_perPage).toList();

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  // The bottom space must pass through the add target button
                  // floating: without this the delete button on the last card
                  // covered FAB and cannot be touched at all.
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.targetTouch + Spacing.xxl,
                  ),
                  itemCount: potong.length + 1,
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: Spacing.md),
                        child: Reveal(
                          child: _TargetSummary(
                            collected: totalCollected,
                            target: totalTarget,
                            count: list.length,
                            achieved: achievedCount,
                          ),
                        ),
                      );
                    }
                    final goal = potong[i - 1];
                    return Reveal(
                      index: i - 1,
                      child: _CardTarget(
                        goal: goal,
                        collected: mapTarget[goal.id] ?? 0,
                        canTransfer: list.length > 1,
                      ),
                    );
                  },
                ),
              ),
              if (totalPage > 1)
                _NavigationPage(
                  page: page,
                  totalPage: totalPage,
                  amountTarget: list.length,
                  onSelect: (fresh) => setState(() => _page = fresh),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Combined progress across every savings target.
class _TargetSummary extends StatelessWidget {
  const _TargetSummary({
    required this.collected,
    required this.target,
    required this.count,
    required this.achieved,
  });

  final int collected;
  final int target;
  final int count;
  final int achieved;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final ratio = target <= 0 ? 0.0 : (collected / target).clamp(0.0, 1.0);
    final valueStyle = (themeData.textTheme.titleMedium ?? const TextStyle())
        .copyWith(fontWeight: FontWeight.w700)
        .tabular;
    final percentStyle = (themeData.textTheme.labelMedium ?? const TextStyle())
        .copyWith(
          color: themeData.colorScheme.primary,
          fontWeight: FontWeight.w600,
        )
        .tabular;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total terkumpul',
                        style: themeData.textTheme.labelMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(formatRupiah(collected), style: valueStyle),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.sm,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: themeData.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: Text(_formatPercent(ratio), style: percentStyle),
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            SmoothProgressBar(
              value: ratio,
              minHeight: 7,
              backgroundColor: themeData.colorScheme.surfaceContainerHigh,
            ),
            const SizedBox(height: Spacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatRupiah(target)} total target',
                    style: themeData.textTheme.bodySmall?.tabular,
                  ),
                ),
                Text(
                  '$count target${achieved > 0 ? ' · $achieved tercapai' : ''}',
                  style: themeData.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Page controls at the foot of the target list.
class _NavigationPage extends StatelessWidget {
  const _NavigationPage({
    required this.page,
    required this.totalPage,
    required this.amountTarget,
    required this.onSelect,
  });

  final int page;
  final int totalPage;
  final int amountTarget;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        // The add target button floats in the bottom right corner and covers
        // “next page” arrow; the foot of the yard is raised above the height
        // the button so that the arrows can still be touched.
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          0,
          Spacing.lg,
          Spacing.targetTouch + Spacing.xl,
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: page > 0 ? () => onSelect(page - 1) : null,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Halaman sebelumnya',
            ),
            Expanded(
              child: Text(
                'Halaman ${page + 1} dari $totalPage · '
                '$amountTarget target',
                textAlign: TextAlign.center,
                style: themeData.textTheme.labelMedium,
              ),
            ),
            IconButton(
              onPressed: page < totalPage - 1 ? () => onSelect(page + 1) : null,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Halaman berikutnya',
            ),
          ],
        ),
      ),
    );
  }
}

enum _TargetMenuAction { setBalance, delete }

String _formatPercent(double ratio) {
  final value = ratio * 100;
  if (value >= 99.95) return '100%';
  final text = value.toStringAsFixed(1);
  return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}%';
}

/// One target card along with available action funds.
class _CardTarget extends ConsumerWidget {
  const _CardTarget({
    required this.goal,
    required this.collected,
    required this.canTransfer,
  });

  final SavingsGoal goal;
  final int collected;
  final bool canTransfer;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repo = await ref.read(goalRepositoryProvider.future);
    // Returned funds are calculated per wallet so users know where the money
    // went before deleting.
    final back = await repo.fundBackPerWallet(goal.id);
    final hasTransfer = await repo.hasTransfers(goal.id);
    final totalBack = back.values.fold<int>(0, (a, b) => a + b);
    final withoutOrigin = collected - totalBack;

    if (!context.mounted) return;
    final yakin = await confirmSimple(
      context,
      title: 'Hapus target?',
      message: [
        if (totalBack > 0)
          '${formatRupiah(totalBack)} kembali ke '
              '${back.length} dompet asalnya.',
        if (withoutOrigin > 0)
          '${formatRupiah(withoutOrigin)} berasal dari dana tanpa '
              'asal dompet, jadi tidak kembali ke dompet mana pun.',
        if (hasTransfer) 'Transfer antar target yang terkait ikut dibatalkan.',
        'Riwayat target ini ikut dihapus.',
      ].join(' '),
    );
    if (!yakin) return;
    await repo.delete(goal.id);
    await syncWidget(ref);
  }

  Future<void> _transfer(BuildContext context, WidgetRef ref) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'Transfer dana'),
        builder: (_) => AddTransactionPage(transferFromGoalId: goal.id),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeData = Theme.of(context);
    final ratio = goal.targetAmount == 0
        ? 0.0
        : (collected / goal.targetAmount).clamp(0.0, 1.0);
    final goalColor = Color(goal.color);
    final achieved = goal.targetAmount > 0 && collected >= goal.targetAmount;
    final titleStyle = (themeData.textTheme.bodyLarge ?? const TextStyle())
        .copyWith(fontWeight: FontWeight.w600);

    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.md),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: goalColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: Icon(iconFrom(goal.icon), size: 22, color: goalColor),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              goal.name,
                              style: titleStyle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (achieved)
                            Padding(
                              padding: const EdgeInsets.only(left: Spacing.xs),
                              child: Semantics(
                                label: 'Target tercapai',
                                child: Icon(
                                  Icons.check_circle,
                                  size: 18,
                                  color: themeData.colorScheme.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatRupiah(collected)} dari '
                        '${formatRupiah(goal.targetAmount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (themeData.textTheme.bodySmall ?? const TextStyle())
                                .tabular,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Spacing.xs),
                PopupMenuButton<_TargetMenuAction>(
                  tooltip: 'Opsi target',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert, size: 22),
                  onSelected: (action) async {
                    switch (action) {
                      case _TargetMenuAction.setBalance:
                        await showFundTarget(
                          context,
                          goal,
                          direction: FundDirection.set,
                          collected: collected,
                        );
                      case _TargetMenuAction.delete:
                        await _delete(context, ref);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: _TargetMenuAction.setBalance,
                      child: Row(
                        children: [
                          Icon(Icons.tune, size: 18),
                          SizedBox(width: Spacing.sm),
                          Text('Setel saldo'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _TargetMenuAction.delete,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: themeData.colorScheme.error,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Text(
                            'Hapus target',
                            style: TextStyle(
                              color: themeData.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            Row(
              children: [
                Expanded(
                  child: SmoothProgressBar(
                    value: ratio,
                    minHeight: 8,
                    color: goalColor,
                    backgroundColor: themeData.colorScheme.surfaceContainerHigh,
                  ),
                ),
                const SizedBox(width: Spacing.sm),
                Text(
                  _formatPercent(ratio),
                  style: (themeData.textTheme.labelMedium ?? const TextStyle())
                      .copyWith(fontWeight: FontWeight.w600, color: goalColor)
                      .tabular,
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            Row(
              children: [
                Expanded(
                  child: _TargetAction(
                    icon: Icons.add_rounded,
                    label: 'Tambah',
                    onTap: () =>
                        showFundTarget(context, goal, collected: collected),
                  ),
                ),
                Expanded(
                  child: _TargetAction(
                    icon: Icons.remove_rounded,
                    label: 'Tarik',
                    onTap: collected <= 0
                        ? null
                        : () => showFundTarget(
                            context,
                            goal,
                            direction: FundDirection.outflow,
                            collected: collected,
                          ),
                  ),
                ),
                Expanded(
                  child: _TargetAction(
                    icon: Icons.swap_horiz_rounded,
                    label: 'Transfer',
                    onTap: collected <= 0 || !canTransfer
                        ? null
                        : () => _transfer(context, ref),
                  ),
                ),
                Expanded(
                  child: _TargetAction(
                    icon: Icons.history_rounded,
                    label: 'Riwayat',
                    onTap: () => showHistoryTarget(context, goal),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact action tile at the bottom of one target card.
class _TargetAction extends StatelessWidget {
  const _TargetAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final enabled = onTap != null;
    final iconColor = enabled
        ? themeData.colorScheme.primary
        : themeData.colorScheme.onSurfaceVariant.withValues(alpha: 0.4);
    final textColor = enabled
        ? themeData.colorScheme.onSurface
        : themeData.colorScheme.onSurfaceVariant.withValues(alpha: 0.5);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.control),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: iconColor),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (themeData.textTheme.bodySmall ?? const TextStyle())
                    .copyWith(color: textColor, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetTarget extends ConsumerStatefulWidget {
  const _SheetTarget();

  @override
  ConsumerState<_SheetTarget> createState() => _SheetTargetState();
}

class _SheetTargetState extends ConsumerState<_SheetTarget> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  final _fundStart = TextEditingController();
  String _icon = 'savings';
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _fundStart.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final amount = parseRupiah(_target.text) ?? 0;
    if (name.isEmpty || amount <= 0 || _busy) return;

    setState(() => _busy = true);
    final repo = await ref.read(goalRepositoryProvider.future);
    final id = await repo.save(
      name: name,
      targetAmount: amount,
      icon: _icon,
      color: 0xFF1E6B4E,
    );

    // Funds already owned are recorded as deposits without a wallet, so that
    // progress is instantly correct without deducting any wallet balance.
    final fundStart = parseRupiah(_fundStart.text) ?? 0;
    if (fundStart > 0) {
      await repo.addFund(goalId: id, amount: fundStart);
    }
    await syncWidget(ref);

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Target baru', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _name,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Nama target'),
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(labelText: 'Nominal target'),
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _fundStart,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Dana saat ini (opsional)',
                helperText:
                    'Isi bila sudah punya sebagian dananya. Tidak memotong '
                    'saldo dompet.',
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: Spacing.md),
            IconPickerField(
              icon: _icon,
              onChanged: (name) => setState(() => _icon = name),
            ),
            const SizedBox(height: Spacing.lg),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
