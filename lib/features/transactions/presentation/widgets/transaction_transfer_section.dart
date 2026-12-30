import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/format/format.dart';
import '../../../../core/format/icons.dart';
import '../../../../core/theme/metrics.dart';
import '../../../../core/widgets/components.dart';
import '../../data/asset_transfer.dart';
import 'transaction_account_section.dart';

/// Transfer form for every account pair: wallets and savings targets.
class TransactionTransferForm extends StatelessWidget {
  const TransactionTransferForm({
    super.key,
    required this.wallet,
    required this.balanceWallet,
    required this.savings,
    required this.collectedByGoal,
    required this.from,
    required this.to,
    required this.onFrom,
    required this.onTo,
    required this.onCreateWallet,
  });

  final AsyncValue<List<Wallet>> wallet;
  final Map<String, int> balanceWallet;
  final List<SavingsGoal> savings;
  final Map<String, int> collectedByGoal;
  final TransferAccountRef? from;
  final TransferAccountRef? to;
  final ValueChanged<TransferAccountRef> onFrom;
  final ValueChanged<TransferAccountRef> onTo;
  final VoidCallback onCreateWallet;

  @override
  Widget build(BuildContext context) {
    final walletList = wallet.value ?? const <Wallet>[];
    final totalAccounts = walletList.length + savings.length;

    if (wallet.hasValue && totalAccounts < 2) {
      return NotYetAvailableWallet(
        onCreate: onCreateWallet,
        message: totalAccounts == 0
            ? 'Belum ada dompet atau target tabungan. Transfer butuh minimal '
                  'dua akun.'
            : 'Transfer butuh minimal dua akun. Buat dompet lagi untuk '
                  'melanjutkan.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading(
          title: 'Dari',
          subtitle: 'Sumber dana yang akan dikurangi',
          icon: Icons.call_made_rounded,
        ),
        _AccountPicker(
          wallet: wallet,
          balanceWallet: balanceWallet,
          savings: savings,
          collectedByGoal: collectedByGoal,
          selected: from,
          excluded: null,
          onSelect: onFrom,
          onCreateWallet: onCreateWallet,
        ),
        const SizedBox(height: Spacing.xl),
        const SectionHeading(
          title: 'Ke',
          subtitle: 'Akun tujuan yang akan menerima dana',
          icon: Icons.call_received_rounded,
        ),
        _AccountPicker(
          wallet: wallet,
          balanceWallet: balanceWallet,
          savings: savings,
          collectedByGoal: collectedByGoal,
          selected: to,
          excluded: from,
          onSelect: onTo,
          onCreateWallet: onCreateWallet,
        ),
      ],
    );
  }
}

/// One side of a transfer: collapsible wallet and savings groups with staged
/// rows so a long account list does not stretch the form.
class _AccountPicker extends StatefulWidget {
  const _AccountPicker({
    required this.wallet,
    required this.balanceWallet,
    required this.savings,
    required this.collectedByGoal,
    required this.selected,
    required this.excluded,
    required this.onSelect,
    required this.onCreateWallet,
  });

  final AsyncValue<List<Wallet>> wallet;
  final Map<String, int> balanceWallet;
  final List<SavingsGoal> savings;
  final Map<String, int> collectedByGoal;
  final TransferAccountRef? selected;
  final TransferAccountRef? excluded;
  final ValueChanged<TransferAccountRef> onSelect;
  final VoidCallback onCreateWallet;

  @override
  State<_AccountPicker> createState() => _AccountPickerState();
}

class _AccountPickerState extends State<_AccountPicker> {
  static const int _visibleLimit = 6;

  bool _walletOpen = true;
  bool _savingsOpen = false;
  bool _allWallets = false;
  bool _allSavings = false;

  @override
  void initState() {
    super.initState();
    _savingsOpen = widget.selected?.kind == TransferAccountKind.savingGoal;
  }

  @override
  void didUpdateWidget(covariant _AccountPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected?.kind == TransferAccountKind.savingGoal &&
        widget.selected != oldWidget.selected) {
      _savingsOpen = true;
    }
  }

  List<T> _visible<T>(
    List<T> all,
    String? selectedId,
    String Function(T) idOf,
    bool showAll,
  ) {
    if (showAll || all.length <= _visibleLimit) return all;
    final head = all.take(_visibleLimit).toList();
    if (selectedId != null && !head.any((item) => idOf(item) == selectedId)) {
      T? selected;
      for (final item in all) {
        if (idOf(item) == selectedId) {
          selected = item;
          break;
        }
      }
      if (selected != null) head[head.length - 1] = selected;
    }
    return head;
  }

  Widget _more({
    required int total,
    required bool expanded,
    required VoidCallback onToggle,
  }) {
    if (total <= _visibleLimit) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: onToggle,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        ),
        child: Text(
          expanded ? 'Tampilkan lebih sedikit' : 'Tampilkan semua ($total)',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final excluded = widget.excluded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.wallet.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const Text('Dompet tidak dapat dimuat.'),
          data: (list) {
            final items = [
              for (final d in list)
                if (excluded?.kind != TransferAccountKind.wallet ||
                    excluded?.id != d.id)
                  d,
            ];
            if (items.isEmpty) return const SizedBox.shrink();
            final visible = _visible<Wallet>(
              items,
              selected?.kind == TransferAccountKind.wallet
                  ? selected?.id
                  : null,
              (d) => d.id,
              _allWallets,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CollapsibleAccountGroup(
                  title: 'Dompet',
                  summary: _summary(
                    items,
                    selected?.kind == TransferAccountKind.wallet
                        ? selected?.id
                        : null,
                    (d) => d.id,
                    (d) => d.name,
                    'dompet',
                    _walletOpen,
                  ),
                  open: _walletOpen,
                  onToggle: () => setState(() => _walletOpen = !_walletOpen),
                  card: AccountOptionsCard(
                    row: [
                      for (final d in visible)
                        AccountOptionRow(
                          name: d.name,
                          icon: iconFrom(d.icon),
                          color: Color(d.color),
                          description: widget.balanceWallet[d.id] == null
                              ? null
                              : formatRupiah(widget.balanceWallet[d.id]!),
                          active:
                              selected?.kind == TransferAccountKind.wallet &&
                              selected?.id == d.id,
                          onTap: () =>
                              widget.onSelect(TransferAccountRef.wallet(d.id)),
                        ),
                    ],
                  ),
                ),
                _more(
                  total: items.length,
                  expanded: _allWallets,
                  onToggle: () => setState(() => _allWallets = !_allWallets),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: Spacing.xs),
        if (widget.savings.isNotEmpty) ...[
          Builder(
            builder: (context) {
              final items = [
                for (final t in widget.savings)
                  if (excluded?.kind != TransferAccountKind.savingGoal ||
                      excluded?.id != t.id)
                    t,
              ];
              if (items.isEmpty) return const SizedBox.shrink();
              final visible = _visible<SavingsGoal>(
                items,
                selected?.kind == TransferAccountKind.savingGoal
                    ? selected?.id
                    : null,
                (t) => t.id,
                _allSavings,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CollapsibleAccountGroup(
                    title: 'Target tabungan',
                    summary: _summary(
                      items,
                      selected?.kind == TransferAccountKind.savingGoal
                          ? selected?.id
                          : null,
                      (t) => t.id,
                      (t) => t.name.isNotEmpty ? t.name : 'Tabungan',
                      'target',
                      _savingsOpen,
                    ),
                    open: _savingsOpen,
                    onToggle: () =>
                        setState(() => _savingsOpen = !_savingsOpen),
                    card: AccountOptionsCard(
                      row: [
                        for (final t in visible)
                          AccountOptionRow(
                            name: t.name.isNotEmpty ? t.name : 'Tabungan',
                            icon: iconFrom(t.icon),
                            color: Color(t.color),
                            description: formatRupiah(
                              widget.collectedByGoal[t.id] ?? 0,
                            ),
                            active:
                                selected?.kind ==
                                    TransferAccountKind.savingGoal &&
                                selected?.id == t.id,
                            onTap: () => widget.onSelect(
                              TransferAccountRef.savingGoal(t.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _more(
                    total: items.length,
                    expanded: _allSavings,
                    onToggle: () => setState(() => _allSavings = !_allSavings),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  String _summary<T>(
    List<T> items,
    String? selectedId,
    String Function(T) idOf,
    String Function(T) labelOf,
    String noun,
    bool open,
  ) {
    final amount = items.length == 1 ? '1 $noun' : '${items.length} $noun';
    if (open) return amount;
    if (selectedId != null) {
      for (final item in items) {
        if (idOf(item) == selectedId) return labelOf(item);
      }
    }
    return amount;
  }
}
