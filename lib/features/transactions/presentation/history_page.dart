import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/metrics.dart';
import '../data/day_feed.dart';
import '../data/transaction_repository.dart';
import 'add_transaction_page.dart';
import 'transaction_tile.dart';
import 'transfer_tile.dart';

/// The number of rows loaded in one go when browsing search results.
const int _sizePage = 50;

/// History filter. All `null`/blank means no filter.
class FilterHistory {
  const FilterHistory({
    this.word = '',
    this.type,
    this.walletId,
    this.categoryIds = const [],
    this.minAmount,
    this.maxAmount,
  });

  final String word;
  final String? type;
  final String? walletId;
  final List<String> categoryIds;
  final int? minAmount;
  final int? maxAmount;

  /// When the filter is active, the per day list is replaced by search results across dates.
  bool get active =>
      word.trim().isNotEmpty ||
      type != null ||
      walletId != null ||
      categoryIds.isNotEmpty ||
      minAmount != null ||
      maxAmount != null;

  int get amountFilter => [
    type != null,
    walletId != null,
    categoryIds.isNotEmpty,
    minAmount != null || maxAmount != null,
  ].where((active) => active).length;

  bool get availableAmount => minAmount != null || maxAmount != null;
}

final _filterProvider = StateProvider.autoDispose<FilterHistory>(
  (ref) => const FilterHistory(),
);

final _limitProvider = StateProvider.autoDispose<int>((ref) => _sizePage);

final _resultsProvider = StreamProvider.autoDispose<List<RowTransaction>>((
  ref,
) {
  final filter = ref.watch(_filterProvider);
  final limit = ref.watch(_limitProvider);
  final repo = ref.watch(transactionRepositoryProvider);

  return repo.when(
    data: (r) => r.search(
      word: filter.word,
      type: filter.type,
      walletId: filter.walletId,
      categoryIds: filter.categoryIds,
      minAmount: filter.minAmount,
      maxAmount: filter.maxAmount,
      limit: limit,
    ),
    loading: () => const Stream.empty(),
    error: (_, _) => Stream.value(const <RowTransaction>[]),
  );
});

/// The earliest transaction date is used as a sliding day limit.
final _earliestProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  final repo = await ref.watch(transactionRepositoryProvider.future);
  return repo.dateEarliest();
});

/// Transaction history.
///
/// Two modes: swipe by day (default) and current cross-date search results
/// there are keywords or filters.
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key, this.initialQuery});

  /// Optional search text used when opened from global search.
  final String? initialQuery;

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _pauseSearch;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadAgainWhenInEnd);
    final initial = widget.initialQuery?.trim() ?? '';
    if (initial.isNotEmpty) {
      _search.text = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(_filterProvider.notifier).state = FilterHistory(word: initial);
        ref.read(_limitProvider.notifier).state = _sizePage;
      });
    }
  }

  @override
  void dispose() {
    _pauseSearch?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Each tap does not trigger a query; wait 250 ms since the last tap.
  void _wordsChanged(String value) {
    _pauseSearch?.cancel();
    _pauseSearch = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      final previous = ref.read(_filterProvider);
      ref.read(_filterProvider.notifier).state = FilterHistory(
        word: value,
        type: previous.type,
        walletId: previous.walletId,
        categoryIds: previous.categoryIds,
        minAmount: previous.minAmount,
        maxAmount: previous.maxAmount,
      );
      ref.read(_limitProvider.notifier).state = _sizePage;
      _scrollToTop();
    });
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _loadAgainWhenInEnd() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.maxScrollExtent <= 0) return;
    if (position.pixels < position.maxScrollExtent - 200) return;
    final results = ref.read(_resultsProvider);
    if (results.isLoading) return;
    final rows = results.value;
    if (rows == null) return;
    final limit = ref.read(_limitProvider);
    // All rows that match the filter have already been loaded.
    if (rows.length < limit) return;
    ref.read(_limitProvider.notifier).state = limit + _sizePage;
  }

  Future<void> _openFilter() async {
    final start = ref.read(_filterProvider);
    var type = start.type;
    var selectedWalletId = start.walletId;
    final category = {...start.categoryIds};
    final bottom = TextEditingController(
      text: start.minAmount == null
          ? ''
          : formatRupiah(start.minAmount!, withSymbol: false),
    );
    final top = TextEditingController(
      text: start.maxAmount == null
          ? ''
          : formatRupiah(start.maxAmount!, withSymbol: false),
    );

    final results = await showModalBottomSheet<FilterHistory>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: StatefulBuilder(
          builder: (ctx, setState) {
            final wallets = ref.watch(walletAllProvider);
            final listCategory = ref.watch(categoryAllProvider);
            final themeData = Theme.of(ctx);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                Spacing.lg,
                0,
                Spacing.lg,
                MediaQuery.of(ctx).viewInsets.bottom + Spacing.lg,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Filter', style: themeData.textTheme.titleMedium),
                    const SizedBox(height: Spacing.md),
                    Text('Tipe', style: themeData.textTheme.labelMedium),
                    const SizedBox(height: Spacing.xs),
                    Wrap(
                      spacing: Spacing.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('Semua'),
                          selected: type == null,
                          onSelected: (_) => setState(() => type = null),
                        ),
                        ChoiceChip(
                          label: const Text('Pengeluaran'),
                          selected: type == TransactionType.expense,
                          onSelected: (_) =>
                              setState(() => type = TransactionType.expense),
                        ),
                        ChoiceChip(
                          label: const Text('Pemasukan'),
                          selected: type == TransactionType.income,
                          onSelected: (_) =>
                              setState(() => type = TransactionType.income),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.md),
                    Text('Dompet', style: themeData.textTheme.labelMedium),
                    const SizedBox(height: Spacing.xs),
                    wallets.maybeWhen(
                      data: (list) => Wrap(
                        spacing: Spacing.sm,
                        runSpacing: Spacing.sm,
                        children: [
                          ChoiceChip(
                            label: const Text('Semua'),
                            selected: selectedWalletId == null,
                            onSelected: (_) =>
                                setState(() => selectedWalletId = null),
                          ),
                          for (final d in list)
                            ChoiceChip(
                              label: Text(d.name),
                              selected: selectedWalletId == d.id,
                              onSelected: (_) =>
                                  setState(() => selectedWalletId = d.id),
                            ),
                        ],
                      ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: Spacing.md),
                    Text('Kategori', style: themeData.textTheme.labelMedium),
                    const SizedBox(height: Spacing.xs),
                    listCategory.maybeWhen(
                      data: (list) => Wrap(
                        spacing: Spacing.sm,
                        runSpacing: Spacing.sm,
                        children: [
                          for (final k in list)
                            FilterChip(
                              label: Text(k.name),
                              selected: category.contains(k.id),
                              onSelected: (select) => setState(() {
                                if (select) {
                                  category.add(k.id);
                                } else {
                                  category.remove(k.id);
                                }
                              }),
                            ),
                        ],
                      ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: Spacing.md),
                    Text(
                      'Rentang nominal',
                      style: themeData.textTheme.labelMedium,
                    ),
                    const SizedBox(height: Spacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: bottom,
                            keyboardType: TextInputType.number,
                            inputFormatters: const [RupiahInputFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Minimum',
                            ),
                          ),
                        ),
                        const SizedBox(width: Spacing.md),
                        Expanded(
                          child: TextField(
                            controller: top,
                            keyboardType: TextInputType.number,
                            inputFormatters: const [RupiahInputFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Maksimum',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Spacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() {
                              type = null;
                              selectedWalletId = null;
                              category.clear();
                              bottom.clear();
                              top.clear();
                            }),
                            child: const Text('Bersihkan'),
                          ),
                        ),
                        const SizedBox(width: Spacing.md),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.pop(
                              ctx,
                              FilterHistory(
                                word: ref.read(_filterProvider).word,
                                type: type,
                                walletId: selectedWalletId,
                                categoryIds: category.toList(),
                                minAmount: parseRupiah(bottom.text),
                                maxAmount: parseRupiah(top.text),
                              ),
                            ),
                            child: const Text('Terapkan'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    bottom.dispose();
    top.dispose();

    if (results == null) return;
    ref.read(_filterProvider.notifier).state = results;
    ref.read(_limitProvider.notifier).state = _sizePage;
    _scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_filterProvider);
    final earliest = ref.watch(_earliestProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          IconButton(
            onPressed: _openFilter,
            tooltip: 'Filter',
            icon: Badge(
              isLabelVisible: filter.amountFilter > 0,
              label: Text('${filter.amountFilter}'),
              child: const Icon(Icons.tune),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.sm,
              Spacing.lg,
              Spacing.sm,
            ),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Cari catatan, kategori, atau dompet',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Bersihkan pencarian',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          _wordsChanged('');
                        },
                      ),
              ),
              onChanged: _wordsChanged,
            ),
          ),
          if (filter.active)
            Expanded(child: _ResultsSearch(scroll: _scroll))
          else
            Expanded(
              child: earliest.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) =>
                    const Center(child: Text('Riwayat tidak dapat dimuat.')),
                data: (start) => _PagerDaily(
                  start: start == null
                      ? startDay(DateTime.now())
                      : startDay(start),
                  availableData: start != null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Default mode: one day per page, swipe left/right or use arrows.
class _PagerDaily extends StatefulWidget {
  const _PagerDaily({required this.start, required this.availableData});

  final DateTime start;
  final bool availableData;

  @override
  State<_PagerDaily> createState() => _PagerDailyState();
}

class _PagerDailyState extends State<_PagerDaily> {
  late PageController _pager;
  late int _index;
  late int _total;

  @override
  void initState() {
    super.initState();
    _computeRepeat(moveToLast: true);
  }

  @override
  void didUpdateWidget(covariant _PagerDaily previous) {
    super.didUpdateWidget(previous);
    final newTotal = _computeTotal();
    if (newTotal != _total || previous.start != widget.start) {
      _pager.dispose();
      _computeRepeat(moveToLast: true);
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  int _computeTotal() =>
      differenceDay(widget.start, startDay(DateTime.now())) + 1;

  void _computeRepeat({required bool moveToLast}) {
    _total = _computeTotal().clamp(1, 100000);
    _index = moveToLast ? _total - 1 : _index.clamp(0, _total - 1);
    _pager = PageController(initialPage: _index);
  }

  DateTime get _day => widget.start.add(Duration(days: _index));

  void _move(int delta) {
    final target = (_index + delta).clamp(0, _total - 1);
    if (target == _index) return;
    _pager.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: widget.start,
      lastDate: startDay(DateTime.now()),
      locale: const Locale('id', 'ID'),
    );
    if (selected == null || !mounted) return;
    final index = differenceDay(widget.start, selected).clamp(0, _total - 1);
    _pager.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    if (!widget.availableData) {
      return Center(
        child: Text(
          'Belum ada transaksi.',
          style: themeData.textTheme.bodySmall,
        ),
      );
    }

    final day = _day;

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _index > 0 ? () => _move(-1) : null,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Hari sebelumnya',
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: _selectDate,
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(
                  labelDay(day),
                  style: themeData.textTheme.labelLarge,
                ),
              ),
            ),
            IconButton(
              onPressed: _index < _total - 1 ? () => _move(1) : null,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Hari berikutnya',
            ),
          ],
        ),
        Expanded(
          child: PageView.builder(
            controller: _pager,
            itemCount: _total,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (_, index) =>
                _ListDay(day: widget.start.add(Duration(days: index))),
          ),
        ),
      ],
    );
  }
}

/// List of one day's transactions along with subtotals.
class _ListDay extends ConsumerWidget {
  const _ListDay({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(dayFeedProvider(day));
    final summary = ref.watch(summaryDayProvider(day));
    final themeData = Theme.of(context);

    return feed.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Center(child: Text('Transaksi tidak dapat dimuat.')),
      data: (entries) {
        if (entries.isEmpty) {
          return Center(
            child: Text(
              'Tidak ada transaksi pada tanggal ini.',
              style: themeData.textTheme.bodySmall,
            ),
          );
        }

        final total = summary.value ?? (inflow: 0, outflow: 0);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            0,
            Spacing.lg,
            Spacing.xxl,
          ),
          itemCount: entries.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return _RowHead(
                head: _HeadDay(
                  day: day,
                  inflow: total.inflow,
                  outflow: total.outflow,
                ),
              );
            }
            final entry = entries[i - 1];
            return switch (entry) {
              TransactionEntry(:final row) => TransactionTile(
                row: row,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'Ubah transaksi'),
                    builder: (_) =>
                        AddTransactionPage(transactionId: row.transaction.id),
                  ),
                ),
              ),
              TransferEntry() => TransferTile(entry: entry),
            };
          },
        );
      },
    );
  }
}

/// Search results across dates, grouped by day.
class _ResultsSearch extends ConsumerWidget {
  const _ResultsSearch({required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(_resultsProvider);
    final filter = ref.watch(_filterProvider);
    final themeData = Theme.of(context);

    return results.when(
      // Loading more rows keeps the current list mounted so the scroll
      // position survives pagination instead of jumping back to the top.
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Riwayat tidak dapat dimuat.')),
      data: (row) {
        if (row.isEmpty) {
          return Center(
            child: Text(
              'Tidak ada hasil untuk filter ini.',
              style: themeData.textTheme.bodySmall,
            ),
          );
        }

        final item = _group(row);

        return Column(
          children: [
            if (filter.amountFilter > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  0,
                  Spacing.lg,
                  Spacing.sm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${filter.amountFilter} filter aktif',
                    style: themeData.textTheme.labelSmall,
                  ),
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  0,
                  Spacing.lg,
                  Spacing.xxl,
                ),
                itemCount: item.length,
                itemBuilder: (_, i) {
                  final b = item[i];
                  if (b is _HeadDay) return _RowHead(head: b);

                  final transaction = b as RowTransaction;
                  return TransactionTile(
                    row: transaction,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'Ubah transaksi'),
                        builder: (_) => AddTransactionPage(
                          transactionId: transaction.transaction.id,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  /// Group results by date while calculating daily subtotals.
  List<Object> _group(List<RowTransaction> row) {
    final total = <String, ({int inflow, int outflow})>{};
    for (final b in row) {
      // The adjustment line still appears, but not income/expense
      // that day; The subtotal may not increase accordingly.
      if (b.transaction.source == TransactionSource.adjustment) continue;
      final day = startDay(
        DateTime.fromMillisecondsSinceEpoch(b.transaction.occurredAt),
      );
      final key = day.toIso8601String();
      final previous = total[key] ?? (inflow: 0, outflow: 0);
      total[key] = b.transaction.type == TransactionType.income
          ? (
              inflow: previous.inflow + b.transaction.amount,
              outflow: previous.outflow,
            )
          : (
              inflow: previous.inflow,
              outflow: previous.outflow + b.transaction.amount,
            );
    }

    final results = <Object>[];
    String? keyActive;
    for (final b in row) {
      final day = startDay(
        DateTime.fromMillisecondsSinceEpoch(b.transaction.occurredAt),
      );
      final key = day.toIso8601String();
      if (key != keyActive) {
        keyActive = key;
        final subtotal = total[key] ?? (inflow: 0, outflow: 0);
        results.add(
          _HeadDay(
            day: day,
            inflow: subtotal.inflow,
            outflow: subtotal.outflow,
          ),
        );
      }
      results.add(b);
    }
    return results;
  }
}

/// One-day group heads and their subtotals.
class _HeadDay {
  const _HeadDay({
    required this.day,
    required this.inflow,
    required this.outflow,
  });

  final DateTime day;
  final int inflow;
  final int outflow;
}

class _RowHead extends StatelessWidget {
  const _RowHead({required this.head});

  final _HeadDay head;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final gaya = themeData.textTheme.labelMedium ?? const TextStyle();

    return Padding(
      padding: const EdgeInsets.only(top: Spacing.lg, bottom: Spacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              labelDay(head.day),
              style: themeData.textTheme.labelLarge,
            ),
          ),
          if (head.inflow > 0)
            Text(
              '+${formatRupiah(head.inflow)}',
              style: gaya
                  .copyWith(color: themeData.colorScheme.primary)
                  .tabular,
            ),
          if (head.inflow > 0 && head.outflow > 0)
            const SizedBox(width: Spacing.sm),
          if (head.outflow > 0)
            Text(
              '−${formatRupiah(head.outflow)}',
              style: gaya.copyWith(color: themeData.colorScheme.error).tabular,
            ),
        ],
      ),
    );
  }
}
