import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// The direction of movement of funds towards a savings target.
enum FundDirection {
  /// The money goes to the target; when a wallet is selected, the wallet balance decreases.
  inflow,

  /// Money leaves the target and returns to the wallet.
  outflow,

  /// Sets total savings directly to a specific number.
  set,
}

/// Opened fund sheet for [goal].
///
/// Returns `true` if any changes are saved.
Future<bool> showFundTarget(
  BuildContext context,
  SavingsGoal goal, {
  FundDirection direction = FundDirection.inflow,
  int collected = 0,
}) async {
  final results = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SafeArea(
      top: false,
      child: _SheetFund(goal: goal, direction: direction, collected: collected),
    ),
  );
  return results == true;
}

/// Open the deposit history of a target.
Future<void> showHistoryTarget(BuildContext context, SavingsGoal goal) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SafeArea(top: false, child: _SheetHistory(goal: goal)),
  );
}

/// Sheets add funds, withdraw funds, or set target balance.
///
/// Source/destination wallets are optional: funds may be recorded touchlessly
/// balance of any wallet.
class _SheetFund extends ConsumerStatefulWidget {
  const _SheetFund({
    required this.goal,
    this.direction = FundDirection.inflow,
    this.collected = 0,
  });

  final SavingsGoal goal;
  final FundDirection direction;
  final int collected;

  @override
  ConsumerState<_SheetFund> createState() => _SheetFundState();
}

class _SheetFundState extends ConsumerState<_SheetFund> {
  final _amount = TextEditingController();

  /// `null` means don't use a wallet.
  String? _walletId;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.direction == FundDirection.set && widget.collected > 0) {
      _amount.text = formatRupiah(widget.collected, withSymbol: false);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  bool get _useWallet => widget.direction != FundDirection.set;

  String get _title => switch (widget.direction) {
    FundDirection.inflow => 'Tambah dana',
    FundDirection.outflow => 'Tarik dana',
    FundDirection.set => 'Setel saldo target',
  };

  String get _amountLabel => switch (widget.direction) {
    FundDirection.inflow => 'Nominal',
    FundDirection.outflow => 'Nominal ditarik',
    FundDirection.set => 'Saldo target sekarang',
  };

  Future<void> _save() async {
    final amount = parseRupiah(_amount.text) ?? 0;

    if (widget.direction == FundDirection.set) {
      if (amount == widget.collected || _busy) return;
    } else if (amount <= 0 || _busy) {
      return;
    }

    if (widget.direction == FundDirection.outflow &&
        amount > widget.collected) {
      setState(() {
        _error =
            'Dana terkumpul hanya ${formatRupiah(widget.collected)}. '
            'Tidak bisa menarik lebih dari itu.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final repo = await ref.read(goalRepositoryProvider.future);
    switch (widget.direction) {
      case FundDirection.inflow:
        await repo.addFund(
          goalId: widget.goal.id,
          walletId: _walletId,
          amount: amount,
        );
      case FundDirection.outflow:
        await repo.withdrawFund(
          goalId: widget.goal.id,
          walletId: _walletId,
          amount: amount,
        );
      case FundDirection.set:
        await repo.adjustBalance(goalId: widget.goal.id, newBalance: amount);
    }
    await syncWidget(ref);

    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final wallet = ref.watch(walletActiveProvider);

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
            Text(
              '$_title: ${widget.goal.name}',
              style: themeData.textTheme.titleMedium,
            ),
            if (_useWallet)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: Text(
                  'Terkumpul saat ini ${formatRupiah(widget.collected)}.',
                  style: themeData.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: InputDecoration(
                labelText: _amountLabel,
                errorText: _error,
              ),
            ),
            if (_useWallet) ...[
              const SizedBox(height: Spacing.md),
              Text(
                widget.direction == FundDirection.outflow
                    ? 'Kembalikan ke dompet'
                    : 'Sumber dana',
                style: themeData.textTheme.labelMedium,
              ),
              const SizedBox(height: Spacing.xs),
              wallet.maybeWhen(
                data: (list) => Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.sm,
                  children: [
                    ChoiceChip(
                      label: const Text('Tanpa dompet'),
                      selected: _walletId == null,
                      onSelected: (_) => setState(() => _walletId = null),
                    ),
                    for (final d in list)
                      ChoiceChip(
                        label: Text(d.name),
                        selected: _walletId == d.id,
                        onSelected: (_) => setState(() => _walletId = d.id),
                      ),
                  ],
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                _walletId == null
                    ? 'Tanpa dompet: saldo dompet tidak berubah, hanya progres '
                          'target yang tercatat.'
                    : widget.direction == FundDirection.outflow
                    ? 'Dana dikembalikan ke dompet yang dipilih.'
                    : 'Dana dicatat sebagai keluar dari dompet yang dipilih.',
                style: themeData.textTheme.bodySmall,
              ),
            ],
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

/// Deposit and withdrawal history of a target.
///
/// History is loaded in increments of 30 lines. Targets that can be used for years
/// have thousands of deposits; loading them all at once makes this sheet slow
/// opened and wastes memory, while the list can only be scrolled without
/// stopping also makes it difficult for users to see the beginning of their history.
class _SheetHistory extends ConsumerStatefulWidget {
  const _SheetHistory({required this.goal});

  final SavingsGoal goal;

  @override
  ConsumerState<_SheetHistory> createState() => _SheetHistoryState();
}

class _SheetHistoryState extends ConsumerState<_SheetHistory> {
  static const int _stage = 30;

  int _limit = _stage;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final history = ref.watch(
      historyTargetProvider((goalId: widget.goal.id, limit: _limit)),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, control) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              Spacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Riwayat: ${widget.goal.name}',
                        style: themeData.textTheme.titleMedium,
                      ),
                      Text(
                        'Hapus catatan untuk membatalkan transaksinya.',
                        style: themeData.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                  tooltip: 'Tutup',
                ),
              ],
            ),
          ),
          Expanded(
            child: history.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) =>
                  const Center(child: Text('Riwayat tidak dapat dimuat.')),
              data: (all) {
                if (all.isEmpty) {
                  return const Center(child: Text('Belum ada catatan.'));
                }

                // `semua` has been limited to `_batas`, so as long as there are numbers
                // fits the border, there is likely another row below it.
                final stillAvailable = all.length >= _limit;
                final row = all;

                return ListView.separated(
                  controller: control,
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    0,
                    Spacing.lg,
                    Spacing.xl,
                  ),
                  itemCount: row.length + (stillAvailable ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Spacing.sm),
                  itemBuilder: (context, i) {
                    if (i == row.length) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.only(top: Spacing.sm),
                          child: TextButton.icon(
                            onPressed: () => setState(() => _limit += _stage),
                            icon: const Icon(Icons.expand_more, size: 18),
                            label: const Text('Muat 30 catatan lagi'),
                          ),
                        ),
                      );
                    }

                    final b = row[i];
                    final inflow = b.deposit.amount >= 0;
                    final amount = b.deposit.amount.abs();
                    final time = DateTime.fromMillisecondsSinceEpoch(
                      b.deposit.occurredAt,
                    );
                    final note = b.deposit.note ?? '';
                    final transferOut = note.startsWith('Transfer ke ');
                    final transferIn = note.startsWith('Transfer dari ');
                    final transfer = transferOut || transferIn;
                    final title = transferOut
                        ? 'Transfer keluar'
                        : transferIn
                        ? 'Transfer masuk'
                        : inflow
                        ? 'Setoran'
                        : 'Penarikan';

                    return _CardDeposit(
                      title: title,
                      amount: amount,
                      inflow: inflow,
                      description: [
                        '${formatDateComplete(time)} · ${formatHour(time)}',
                        if (b.walletName != null) b.walletName!,
                        if (note.isNotEmpty) note,
                        if (!transfer &&
                            b.deposit.walletId == null &&
                            b.deposit.amount >= 0)
                          'tanpa asal dompet',
                      ].join(' · '),
                      icon: transfer
                          ? Icons.swap_horiz_rounded
                          : inflow
                          ? Icons.south_west
                          : Icons.north_east,
                      onDelete: () async {
                        final yakin = await confirmSimple(
                          context,
                          title: 'Hapus catatan ini?',
                          message: transfer
                              ? 'Kedua catatan transfer (target asal dan '
                                    'tujuan) ikut dihapus.'
                              : inflow
                              ? 'Dana setoran dikeluarkan dari target. Bila '
                                    'bersumber dari dompet, saldo dompet '
                                    'dikembalikan.'
                              : 'Penarikan dibatalkan dan dananya kembali ke '
                                    'target.',
                        );
                        if (!yakin) return;
                        final repo = await ref.read(
                          goalRepositoryProvider.future,
                        );
                        await repo.deleteDeposit(b.deposit.id);
                        await syncWidget(ref);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of deposit records on the history sheet.
class _CardDeposit extends StatelessWidget {
  const _CardDeposit({
    required this.title,
    required this.amount,
    required this.inflow,
    required this.description,
    required this.onDelete,
    this.icon,
  });

  final String title;
  final int amount;
  final bool inflow;
  final String description;
  final VoidCallback onDelete;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = inflow
        ? themeData.colorScheme.primary
        : themeData.colorScheme.error;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.sm,
        Spacing.xs,
        Spacing.sm,
      ),
      decoration: BoxDecoration(
        color: themeData.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: themeData.colorScheme.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon ?? (inflow ? Icons.south_west : Icons.north_east),
              size: 20,
              color: color,
            ),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: themeData.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: Spacing.xs),
                      Text(
                        '${inflow ? '+' : '-'}${formatRupiah(amount)}',
                        style:
                            (themeData.textTheme.bodyMedium ??
                                    const TextStyle())
                                .copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w600,
                                )
                                .tabular,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(description, style: themeData.textTheme.bodySmall),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, size: 18),
            tooltip: 'Hapus catatan',
            color: themeData.colorScheme.error,
          ),
        ],
      ),
    );
  }
}
