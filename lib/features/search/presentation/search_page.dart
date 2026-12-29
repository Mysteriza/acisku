import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../transactions/data/transaction_repository.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../../transactions/presentation/history_page.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../../wallets/presentation/wallet_sheet.dart';
import '../domain/search_filter.dart';

/// Global search across transactions, notes, savings targets, wallets, and
/// categories. Transaction queries are debounced and streamed from SQLite.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() => _query = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _query = '');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cari'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              0,
              Spacing.lg,
              Spacing.sm,
            ),
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari transaksi, target, dompet, catatan',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Bersihkan pencarian',
                        icon: const Icon(Icons.close),
                        onPressed: _clear,
                      ),
              ),
              onChanged: _changed,
            ),
          ),
        ),
      ),
      body: _query.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.search,
                      size: 40,
                      color: themeData.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: Spacing.md),
                    Text(
                      'Cari di seluruh catatan',
                      textAlign: TextAlign.center,
                      style: themeData.textTheme.titleMedium,
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      'Ketik nama transaksi, catatan, target tabungan, dompet, '
                      'atau kategori.',
                      textAlign: TextAlign.center,
                      style: themeData.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          : _SearchResults(query: _query),
    );
  }
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeData = Theme.of(context);
    final transactions = ref.watch(
      transactionSearchProvider((word: query, limit: 10)),
    );
    final targets = ref.watch(targetProvider);
    final wallets = ref.watch(walletActiveProvider);
    final categories = ref.watch(categoryAllProvider);
    final balances = {
      for (final row
          in ref.watch(balanceWalletProvider).value ?? const <WalletBalance>[])
        row.walletId: row.balance,
    };
    final goals = filterGoals(targets.value ?? const [], query);
    final progress = {
      for (final row
          in ref.watch(progressTargetProvider).value ?? const <GoalProgress>[])
        row.goalId: row.collected,
    };
    final walletList = filterWallets(wallets.value ?? const [], query);
    final categoryList = filterCategories(categories.value ?? const [], query);
    final txList = transactions.value ?? const <RowTransaction>[];
    final loading =
        transactions.isLoading &&
        targets.isLoading &&
        wallets.isLoading &&
        categories.isLoading;
    final empty =
        !loading &&
        goals.isEmpty &&
        walletList.isEmpty &&
        categoryList.isEmpty &&
        txList.isEmpty;

    if (empty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: EmptySection(
            icon: Icons.search_off_outlined,
            title: 'Tidak ada hasil untuk "$query"',
            description: 'Coba kata lain atau periksa ejaan pencarian.',
          ),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        if (loading) const SliverToBoxAdapter(child: LinearProgressIndicator()),
        if (goals.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _SectionTitle(title: 'Target tabungan', count: goals.length),
          ),
          SliverList.builder(
            itemCount: goals.length,
            itemBuilder: (context, index) {
              final goal = goals[index];
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  0,
                  Spacing.lg,
                  Spacing.sm,
                ),
                child: _SearchRow(
                  icon: iconFrom(goal.icon),
                  color: Color(goal.color),
                  title: goal.name,
                  subtitle:
                      '${formatRupiah(progress[goal.id] ?? 0)} dari '
                      '${formatRupiah(goal.targetAmount)}',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'Target tabungan'),
                      builder: (_) => const GoalFormPage(),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
        if (walletList.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _SectionTitle(title: 'Dompet', count: walletList.length),
          ),
          SliverList.builder(
            itemCount: walletList.length,
            itemBuilder: (context, index) {
              final wallet = walletList[index];
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  0,
                  Spacing.lg,
                  Spacing.sm,
                ),
                child: _SearchRow(
                  icon: iconFrom(wallet.icon),
                  color: Color(wallet.color),
                  title: wallet.name,
                  subtitle:
                      '${labelType(wallet.type)} · '
                      '${formatRupiah(balances[wallet.id] ?? wallet.initialBalance)}',
                  onTap: () => showFormWallet(
                    context,
                    start: wallet,
                    balanceMomentThis:
                        balances[wallet.id] ?? wallet.initialBalance,
                  ),
                ),
              );
            },
          ),
        ],
        if (categoryList.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _SectionTitle(title: 'Kategori', count: categoryList.length),
          ),
          SliverList.builder(
            itemCount: categoryList.length,
            itemBuilder: (context, index) {
              final category = categoryList[index];
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  0,
                  Spacing.lg,
                  Spacing.sm,
                ),
                child: _SearchRow(
                  icon: iconFrom(category.icon),
                  color: Color(category.color),
                  title: category.name,
                  subtitle: category.type == 'income'
                      ? 'Pemasukan'
                      : 'Pengeluaran',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: 'Kategori'),
                      builder: (_) => const CategoryPage(),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
        if (txList.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _SectionTitle(
              title: 'Transaksi',
              count: txList.length,
              suffix: txList.length >= 10 ? '10+' : null,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
              child: SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < txList.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      TransactionTile(
                        row: txList[i],
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(
                              name: 'Ubah transaksi',
                            ),
                            builder: (_) => AddTransactionPage(
                              transactionId: txList[i].transaction.id,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (txList.length >= 10)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(right: Spacing.lg),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'Riwayat'),
                        builder: (_) => HistoryPage(initialQuery: query),
                      ),
                    ),
                    child: const Text('Lihat semua di Riwayat'),
                  ),
                ),
              ),
            ),
        ],
        if (transactions.hasError)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.md,
                Spacing.lg,
                0,
              ),
              child: Text(
                'Transaksi tidak dapat dimuat.',
                style: themeData.textTheme.bodySmall?.copyWith(
                  color: themeData.colorScheme.error,
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: Spacing.xxl)),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count, this.suffix});

  final String title;
  final int count;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.lg,
        Spacing.sm,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: themeData.textTheme.titleMedium)),
          Text(suffix ?? '$count', style: themeData.textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.xs,
        ),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: themeData.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: themeData.textTheme.bodySmall,
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: themeData.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
