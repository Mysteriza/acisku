import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/format/format.dart';
import '../../../../core/format/icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/metrics.dart';
import '../../../../core/widgets/components.dart';

/// Invitation to make a wallet when the wallet doesn't exist yet.
///
/// Without a wallet, transactions can't be stored — so it's a blank state here
/// must provide a way out, not just information. The old guide said
/// "make a wallet first on Home", even though Home doesn't have wallet creation;
/// this button directly opens the actual wallet form.
class NotYetAvailableWallet extends StatelessWidget {
  const NotYetAvailableWallet({
    super.key,
    required this.onCreate,
    this.message,
  });

  final VoidCallback onCreate;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: themeData.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: themeData.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  message ??
                      'Belum ada dompet. Dompet dipakai untuk mencatat ke mana '
                          'uang masuk dan keluar.',
                  style: themeData.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: const Text('Buat dompet'),
          ),
        ],
      ),
    );
  }
}

/// List of sources of funds: wallet, and on expenses, savings target.
///
/// The form is a row of labels, not a row of chips. Long names don't cut it
/// line, the balance of each source is visible, and wallets are no longer mixed with targets
/// savings without explanation.
///
/// The group can be folded. The wallet is open for almost all transactions
/// get paid from there; savings targets folded because they were only used occasionally
/// as a source of expenditure. That way the list doesn't force scrolling
/// long before getting to the categories.
class TransactionSourceSelector extends StatefulWidget {
  const TransactionSourceSelector({
    super.key,
    required this.wallet,
    required this.balanceWallet,
    required this.savings,
    required this.remainingSavings,
    required this.walletId,
    required this.goalId,
    required this.onCreateWallet,
    required this.onSelectWallet,
    required this.onSelectSavings,
  });

  final AsyncValue<List<Wallet>> wallet;
  final Map<String, int> balanceWallet;
  final List<SavingsGoal> savings;
  final Map<String, int> remainingSavings;
  final String? walletId;
  final String? goalId;
  final VoidCallback onCreateWallet;
  final ValueChanged<Wallet> onSelectWallet;
  final ValueChanged<SavingsGoal> onSelectSavings;

  @override
  State<TransactionSourceSelector> createState() =>
      TransactionSourceSelectorState();
}

class TransactionSourceSelectorState extends State<TransactionSourceSelector> {
  static const int _visibleLimit = 6;

  bool _walletOpen = true;
  late bool _savingsOpen = widget.goalId != null;
  bool _allWallets = false;
  bool _allSavings = false;

  @override
  void didUpdateWidget(covariant TransactionSourceSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The source of savings can be selected from voting or old transactions;
    // the group must be open so that its choices are visible.
    if (widget.goalId != null && widget.goalId != oldWidget.goalId) {
      _savingsOpen = true;
    }
  }

  // When open there are enough of them: the name of the option is already on the line, and
  // repeating it at the head of the group makes the name appear twice. Moment
  // folded, the name of the choice is the only clue remaining.
  String _summaryWallet(List<Wallet> list, bool open) {
    final amount = list.length == 1 ? '1 dompet' : '${list.length} dompet';
    if (open) return amount;
    for (final d in list) {
      if (d.id == widget.walletId) return d.name;
    }
    return amount;
  }

  String _summarySavings(bool open) {
    final amount = widget.savings.length == 1
        ? '1 target'
        : '${widget.savings.length} target';
    if (open) return amount;
    for (final t in widget.savings) {
      if (t.id == widget.goalId) {
        return t.name.isNotEmpty ? t.name : 'Tabungan';
      }
    }
    return amount;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading(
          title: 'Sumber dana',
          subtitle: 'Pilih dompet atau tabungan yang dipakai',
          icon: Icons.account_balance_wallet_outlined,
        ),
        widget.wallet.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const Text('Sumber dana tidak dapat dimuat.'),
          data: (list) {
            if (list.isEmpty) {
              return NotYetAvailableWallet(onCreate: widget.onCreateWallet);
            }
            final visibleWallets = _visible<Wallet>(
              list,
              widget.walletId,
              (d) => d.id,
              _allWallets,
            );
            final visibleSavings = _visible<SavingsGoal>(
              widget.savings,
              widget.goalId,
              (t) => t.id,
              _allSavings,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CollapsibleAccountGroup(
                  title: 'Dompet',
                  summary: _summaryWallet(list, _walletOpen),
                  open: _walletOpen,
                  onToggle: () => setState(() => _walletOpen = !_walletOpen),
                  card: AccountOptionsCard(
                    row: [
                      for (final d in visibleWallets)
                        AccountOptionRow(
                          name: d.name,
                          icon: iconFrom(d.icon),
                          color: Color(d.color),
                          description: widget.balanceWallet[d.id] == null
                              ? null
                              : formatRupiah(widget.balanceWallet[d.id]!),
                          active: widget.walletId == d.id,
                          onTap: () => widget.onSelectWallet(d),
                        ),
                    ],
                  ),
                ),
                if (_walletOpen)
                  _more(
                    total: list.length,
                    expanded: _allWallets,
                    onToggle: () => setState(() => _allWallets = !_allWallets),
                  ),
                if (widget.savings.isNotEmpty) ...[
                  const SizedBox(height: Spacing.sm),
                  CollapsibleAccountGroup(
                    title: 'Target tabungan',
                    summary: _summarySavings(_savingsOpen),
                    open: _savingsOpen,
                    onToggle: () =>
                        setState(() => _savingsOpen = !_savingsOpen),
                    card: AccountOptionsCard(
                      row: [
                        for (final t in visibleSavings)
                          AccountOptionRow(
                            name: t.name.isNotEmpty ? t.name : 'Tabungan',
                            icon: iconFrom(t.icon),
                            color: Color(t.color),
                            description: formatRupiah(
                              widget.remainingSavings[t.id] ?? 0,
                            ),
                            active: widget.goalId == t.id,
                            onTap: () => widget.onSelectSavings(t),
                          ),
                      ],
                    ),
                  ),
                  if (_savingsOpen)
                    _more(
                      total: widget.savings.length,
                      expanded: _allSavings,
                      onToggle: () =>
                          setState(() => _allSavings = !_allSavings),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One group of collapsible options, with a summary at the head.
class CollapsibleAccountGroup extends StatelessWidget {
  const CollapsibleAccountGroup({
    super.key,
    required this.title,
    required this.summary,
    required this.open,
    required this.onToggle,
    required this.card,
  });

  final String title;

  /// Short content when folded: name of active option, or number of sources.
  final String summary;
  final bool open;
  final VoidCallback onToggle;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(Radii.control),
            child: Container(
              constraints: const BoxConstraints(minHeight: Spacing.targetTouch),
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              child: Row(
                children: [
                  Text(
                    title,
                    style: themeData.textTheme.titleSmall?.copyWith(
                      color: themeData.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: themeData.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: Spacing.xs),
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: themeData.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: motionDuration(context, Motion.standard),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.only(top: Spacing.xs),
                  child: card,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// The card contains rows of options separated by thin lines.
class AccountOptionsCard extends StatelessWidget {
  const AccountOptionsCard({super.key, required this.row});

  final List<Widget> row;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: themeData.colorScheme.outline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < row.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            row[i],
          ],
        ],
      ),
    );
  }
}

/// One row of options: colored icon, name, number description, select mark.
///
/// Select markers use the same language as the category tiles (background
/// `primaryContainer` and check `primary`), so one screen doesn't have two
/// meaning "chosen".
class AccountOptionRow extends StatelessWidget {
  const AccountOptionRow({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    required this.active,
    required this.onTap,
    this.description,
  });

  final String name;
  final IconData icon;
  final Color color;
  final String? description;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active
            ? themeData.colorScheme.primaryContainer
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: Spacing.targetTouch + 8,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.md,
              vertical: Spacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 16, color: color),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: themeData.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(width: Spacing.sm),
                  Text(
                    description!,
                    maxLines: 1,
                    style: themeData.textTheme.labelMedium?.tabular,
                  ),
                ],
                const SizedBox(width: Spacing.sm),
                // Fixed width so that numbers in all rows are aligned to the right.
                SizedBox(
                  width: 18,
                  height: 18,
                  child: active
                      ? Icon(
                          Icons.check,
                          size: 18,
                          color: themeData.colorScheme.primary,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
