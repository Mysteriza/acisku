import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/widget_bridge/widget_sync.dart';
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

  @override
  Widget build(BuildContext context) {
    final target = ref.watch(targetProvider);
    final progress = ref.watch(progressTargetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Target')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => const SafeArea(top: false, child: _SheetTarget()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Target'),
      ),
      body: target.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Target tidak dapat dimuat.')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('Belum ada target tabungan.'));
          }

          final mapTarget = {
            for (final p in progress.value ?? const <GoalProgress>[])
              p.goalId: p.collected,
          };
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
                  itemCount: potong.length,
                  itemBuilder: (_, i) => _CardTarget(
                    goal: potong[i],
                    collected: mapTarget[potong[i].id] ?? 0,
                  ),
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

/// One target card along with available action funds.
class _CardTarget extends ConsumerWidget {
  const _CardTarget({required this.goal, required this.collected});

  final SavingsGoal goal;
  final int collected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeData = Theme.of(context);
    final ratio = goal.targetAmount == 0
        ? 0.0
        : (collected / goal.targetAmount).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.md),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(iconFrom(goal.icon), size: 18),
                const SizedBox(width: Spacing.xs),
                Expanded(
                  child: Text(goal.name, style: themeData.textTheme.bodyMedium),
                ),
                Text(
                  '${(ratio * 100).toStringAsFixed(2)}%',
                  style: themeData.textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            LinearProgressIndicator(value: ratio, minHeight: 6),
            const SizedBox(height: Spacing.sm),
            Text(
              '${formatRupiah(collected)} dari '
              '${formatRupiah(goal.targetAmount)}',
              style: themeData.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: Spacing.xs,
                    children: [
                      TextButton(
                        onPressed: () =>
                            showFundTarget(context, goal, collected: collected),
                        child: const Text('Tambah'),
                      ),
                      TextButton(
                        onPressed: collected <= 0
                            ? null
                            : () => showFundTarget(
                                context,
                                goal,
                                direction: FundDirection.outflow,
                                collected: collected,
                              ),
                        child: const Text('Tarik'),
                      ),
                      TextButton(
                        onPressed: () => showHistoryTarget(context, goal),
                        child: const Text('Riwayat'),
                      ),
                      TextButton(
                        onPressed: () => showFundTarget(
                          context,
                          goal,
                          direction: FundDirection.set,
                          collected: collected,
                        ),
                        child: const Text('Setel saldo'),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus target',
                  onPressed: () async {
                    final repo = await ref.read(goalRepositoryProvider.future);
                    // Returned funds are calculated per wallet so users know
                    // where the money went before deleting.
                    final back = await repo.fundBackPerWallet(goal.id);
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
                        'Riwayat target ini ikut dihapus.',
                      ].join(' '),
                    );
                    if (!yakin) return;
                    await repo.delete(goal.id);
                    await syncWidget(ref);
                  },
                  icon: Icon(
                    Icons.delete_outline,
                    color: themeData.colorScheme.error,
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
  bool _iconOpen = false;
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
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(labelText: 'Nominal target'),
            ),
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
            const SizedBox(height: Spacing.sm),
            PartFold(
              title: 'Ikon',
              summary: 'Ketuk untuk memilih',
              preview: PlotIcon(
                icon: _icon,
                active: true,
                onTap: () => setState(() => _iconOpen = !_iconOpen),
              ),
              open: _iconOpen,
              onToggle: () => setState(() => _iconOpen = !_iconOpen),
              child: SelectorIcon(
                active: _icon,
                list: iconTargetSavings,
                onSelect: (name) => setState(() {
                  _icon = name;
                  _iconOpen = false;
                }),
              ),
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
