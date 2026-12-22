import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../data/report_repository.dart';
import '../domain/period.dart';
import '../domain/report.dart';

final _periodProvider = StateProvider.autoDispose<PeriodReport>(
  (ref) => PeriodReport.monthThis,
);

final _filterProvider = StateProvider.autoDispose<FilterReport>(
  (ref) => const FilterReport(),
);

/// User selection range for [Custom.ReportPeriod] mode.
final _specialProvider = StateProvider.autoDispose<RangePeriod?>((ref) => null);

final _reportProvider = FutureProvider.autoDispose<Report>((ref) async {
  final period = ref.watch(_periodProvider);
  final filter = ref.watch(_filterProvider);
  final special = ref.watch(_specialProvider);
  // The report figures are calculated in one go, so this report is without revision markers
  // those that have appeared still use the data when first opened. The Reports tab does not
  // never released during application life (IndexedStack), so without triggering
  // These stale numbers persist until the user changes the period.
  await ref.watch(revisionReportProvider.future);
  final repo = await ref.watch(reportRepositoryProvider.future);

  return repo.compute(
    range: computeRange(period, special: special),
    filter: filter,
  );
});

/// Financial reports: summary of figures, period comparisons, donut categories,
/// trends, and biggest expenses.
class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeData = Theme.of(context);
    final period = ref.watch(_periodProvider);
    final filter = ref.watch(_filterProvider);
    final special = ref.watch(_specialProvider);
    final report = ref.watch(_reportProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          IconButton(
            onPressed: () => _openFilter(context, ref),
            icon: Badge(
              isLabelVisible: !filter.empty,
              child: const Icon(Icons.tune),
            ),
            tooltip: 'Filter laporan',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
            // The three most frequently used periods appear live; the rest
            // pass one "Other" pill so that the row does not break 4+3 with edges
            // right hanging.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, p) in const [
                    PeriodReport.dayThis,
                    PeriodReport.sevenDay,
                    PeriodReport.monthThis,
                  ].indexed) ...[
                    if (i > 0) const SizedBox(width: Spacing.sm),
                    _PilPeriod(
                      label: p.label,
                      active: period == p,
                      onTap: () => _selectPeriod(context, ref, p),
                    ),
                  ],
                  const SizedBox(width: Spacing.sm),
                  _PilPeriod(
                    label: _periodAdditional(period) ? period.label : 'Lainnya',
                    active: _periodAdditional(period),
                    onTap: () => _selectPeriodAdditional(context, ref, period),
                  ),
                ],
              ),
            ),
          ),
          if (period == PeriodReport.special && special != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.sm,
                Spacing.lg,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${formatDateShort(special.start)} – '
                  '${formatDateShort(special.end)}'
                  '  ·  ubah',
                  style: themeData.textTheme.labelSmall,
                ),
              ),
            ),
          if (!filter.empty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.sm,
                Spacing.lg,
                0,
              ),
              child: _ChipFilterActive(filter: filter, ref: ref),
            ),
          Expanded(
            child: report.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Text(
                  'Laporan tidak dapat dihitung.',
                  style: themeData.textTheme.bodySmall,
                ),
              ),
              data: (data) {
                if (data.empty) {
                  // The empty state is placed in the middle of the remaining space for the page
                  // leaving no empty half of the screen below.
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.lg),
                      child: EmptySection(
                        icon: Icons.bar_chart_outlined,
                        title: 'Belum ada transaksi',
                        description:
                            'Tidak ada catatan pada periode ini. Coba ganti '
                            'periode atau hapus filter.',
                      ),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.xxl + 64,
                  ),
                  children: [_ReportContent(report: data)],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static bool _periodAdditional(PeriodReport period) => const [
    PeriodReport.monthLalu,
    PeriodReport.tigaMonth,
    PeriodReport.duaTwelveMonth,
    PeriodReport.special,
  ].contains(period);

  /// Selects a period outside the three main presets.
  Future<void> _selectPeriodAdditional(
    BuildContext context,
    WidgetRef ref,
    PeriodReport active,
  ) async {
    final option = await showModalBottomSheet<PeriodReport>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in const [
              PeriodReport.monthLalu,
              PeriodReport.tigaMonth,
              PeriodReport.duaTwelveMonth,
              PeriodReport.special,
            ])
              ListTile(
                title: Text(p.label),
                trailing: p == active ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (option == null || !context.mounted) return;
    await _selectPeriod(context, ref, option);
  }

  /// The special period demands two dates, so the picker opens first.
  /// If the user cancels, the previous period remains in use.
  Future<void> _selectPeriod(
    BuildContext context,
    WidgetRef ref,
    PeriodReport period,
  ) async {
    if (period != PeriodReport.special) {
      ref.read(_periodProvider.notifier).state = period;
      return;
    }

    final now = startDay(DateTime.now());
    final oldRange = ref.read(_specialProvider);
    final chosen = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: oldRange == null
          ? DateTimeRange(
              start: now.subtract(const Duration(days: 29)),
              end: now,
            )
          : DateTimeRange(start: oldRange.start, end: oldRange.end),
      locale: const Locale('id', 'ID'),
      builder: (context, child) {
        final overlay = Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay.copyWith(statusBarColor: Colors.transparent),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (chosen == null || !context.mounted) return;

    ref.read(_specialProvider.notifier).state = RangePeriod(
      start: startDay(chosen.start),
      end: endDay(chosen.end),
    );
    ref.read(_periodProvider.notifier).state = PeriodReport.special;
  }

  Future<void> _openFilter(BuildContext context, WidgetRef ref) async {
    final start = ref.read(_filterProvider);
    var type = start.type;
    var selectedWalletId = start.walletId;
    final category = {...start.categoryIds};

    final saved = await showModalBottomSheet<FilterReport>(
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

            return Padding(
              padding: EdgeInsets.fromLTRB(
                Spacing.lg,
                0,
                Spacing.lg,
                MediaQuery.of(ctx).viewInsets.bottom + Spacing.lg,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Filter', style: Theme.of(ctx).textTheme.titleMedium),
                    const SizedBox(height: Spacing.md),
                    Text('Tipe', style: Theme.of(ctx).textTheme.labelMedium),
                    const SizedBox(height: Spacing.xs),
                    Wrap(
                      spacing: Spacing.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('Semua'),
                          selected: type == null,
                          onSelected: (_) => setState(() => type = null),
                        ),
                        for (final t in ['expense', 'income'])
                          ChoiceChip(
                            label: Text(
                              t == 'expense' ? 'Pengeluaran' : 'Pemasukan',
                            ),
                            selected: type == t,
                            onSelected: (_) => setState(() => type = t),
                          ),
                      ],
                    ),
                    const SizedBox(height: Spacing.md),
                    Text('Dompet', style: Theme.of(ctx).textTheme.labelMedium),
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
                    Text(
                      'Kategori',
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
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
                    const SizedBox(height: Spacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() {
                              type = null;
                              selectedWalletId = null;
                              category.clear();
                            }),
                            child: const Text('Bersihkan'),
                          ),
                        ),
                        const SizedBox(width: Spacing.md),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.pop(
                              ctx,
                              FilterReport(
                                walletId: selectedWalletId,
                                type: type,
                                categoryIds: category.toList(),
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

    if (saved != null) {
      ref.read(_filterProvider.notifier).state = saved;
    }
  }
}

/// Summary of active filters in the form of chips that can be removed individually.
class _ChipFilterActive extends StatelessWidget {
  const _ChipFilterActive({required this.filter, required this.ref});

  final FilterReport filter;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    void edit(FilterReport fresh) =>
        ref.read(_filterProvider.notifier).state = fresh;

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      children: [
        if (filter.type != null)
          InputChip(
            label: Text(filter.type == 'expense' ? 'Pengeluaran' : 'Pemasukan'),
            onDeleted: () => edit(
              FilterReport(
                walletId: filter.walletId,
                categoryIds: filter.categoryIds,
              ),
            ),
          ),
        if (filter.walletId != null)
          InputChip(
            label: const Text('Satu dompet'),
            onDeleted: () => edit(
              FilterReport(type: filter.type, categoryIds: filter.categoryIds),
            ),
          ),
        if (filter.categoryIds.isNotEmpty)
          InputChip(
            label: Text('${filter.categoryIds.length} kategori'),
            onDeleted: () => edit(
              FilterReport(type: filter.type, walletId: filter.walletId),
            ),
          ),
      ],
    );
  }
}

class _ReportContent extends StatelessWidget {
  const _ReportContent({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final percent = report.changePercent;
    final savings = report.rateSavings;
    final oneDay = report.amountDay <= 1;
    final categoryOther = report.perCategory.length > 5
        ? report.perCategory
              .skip(5)
              .fold<int>(0, (amount, k) => amount + k.total)
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _NumberCard(
                label: 'Pemasukan',
                value: report.income,
                color: themeData.colorScheme.secondary,
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: _NumberCard(
                label: 'Pengeluaran',
                value: report.expense,
                color: themeData.colorScheme.error,
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        // Two rows contain two cards, not one wide card disconnecting
        // rhythm. The remaining money is not repeated: the total balance is already on Home,
        // and what is more informative is the share of income.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Metric(
                  label: 'Tingkat tabungan',
                  value: savings == null ? '-' : '$savings%',
                  color: savings == null
                      ? themeData.colorScheme.onSurfaceVariant
                      : (savings < 0
                            ? themeData.colorScheme.error
                            : themeData.colorScheme.primary),
                  description: savings == null
                      ? 'Tanpa pemasukan'
                      : (savings < 0 ? 'Melebihi pemasukan' : 'Dari pemasukan'),
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: _NumberCard(
                  label: 'Rata-rata/transaksi',
                  value: report.averagePerTransaction ?? 0,
                  color: themeData.colorScheme.onSurfaceVariant,
                  description: report.amountExpense == 0
                      ? 'Belum ada pengeluaran'
                      : '${report.amountExpense} transaksi',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _NumberCard(
                  // One day has no useful daily average:
                  // the number is the same as the total. The biggest expense is more
                  // tells where the money goes.
                  label: oneDay ? 'Pengeluaran terbesar' : 'Rata-rata/hari',
                  value: oneDay
                      ? (report.biggest.isEmpty
                            ? 0
                            : report.biggest.first.amount)
                      : report.dailyAverage,
                  color: themeData.colorScheme.onSurfaceVariant,
                  description: oneDay
                      ? (report.biggest.isEmpty
                            ? 'Belum ada pengeluaran'
                            : report.biggest.first.category)
                      : '${report.amountDay} hari kalender',
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(Spacing.md),
                  decoration: BoxDecoration(
                    color: themeData.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(Radii.control),
                    border: Border.all(color: themeData.colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Transaksi', style: themeData.textTheme.labelMedium),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        '${report.amountTransaction}',
                        style: themeData.textTheme.titleLarge,
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        percent == null
                            ? 'Belum ada pembanding'
                            : '${percent > 0 ? '+' : ''}$percent% '
                                  'vs periode lalu',
                        style: themeData.textTheme.labelMedium?.copyWith(
                          // Rising spending = warning; down = good news.
                          color: percent == null
                              ? themeData.colorScheme.onSurfaceVariant
                              : (percent > 0
                                    ? themeData.colorScheme.error
                                    : themeData.colorScheme.secondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
        if (report.perCategory.isNotEmpty) ...[
          Text(
            'Pengeluaran per kategori',
            style: themeData.textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.md),
          SizedBox(
            height: 180,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 48,
                sections: [
                  for (final (i, k) in report.perCategory.take(5).indexed)
                    PieChartSectionData(
                      value: k.total.toDouble(),
                      color: _colorGraph(themeData, i),
                      radius: 32,
                      showTitle: false,
                    ),
                  if (report.perCategory.length > 5)
                    PieChartSectionData(
                      value: report.perCategory
                          .skip(5)
                          .fold<int>(0, (amount, k) => amount + k.total)
                          .toDouble(),
                      color: themeData.colorScheme.outlineVariant,
                      radius: 32,
                      showTitle: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.md),
          for (final (i, k) in report.perCategory.take(5).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.xs),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _colorGraph(themeData, i),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(child: Text(k.name)),
                  Text(
                    '${formatRupiah(k.total)}  '
                    '(${_percentPart(k.total, report.expense)})',
                    style: themeData.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          if (categoryOther > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.xs),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: themeData.colorScheme.outlineVariant,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  const Expanded(child: Text('Kategori lain')),
                  Text(
                    '${formatRupiah(categoryOther)}  '
                    '(${_percentPart(categoryOther, report.expense)})',
                    style: themeData.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          const SizedBox(height: Spacing.xl),
        ],
        if (report.trend.isNotEmpty) ...[
          // Only expenses are graphed. Income can be dozens of times
          // greater than expenditure, and puts both on one scale
          // making the dispensing rod almost invisible.
          Text('Tren pengeluaran', style: themeData.textTheme.titleMedium),
          const SizedBox(height: Spacing.md),
          SizedBox(height: 180, child: _GraphTrend(point: report.trend)),
          const SizedBox(height: Spacing.xl),
        ],
        Text('Pengeluaran terbesar', style: themeData.textTheme.titleMedium),
        const SizedBox(height: Spacing.sm),
        for (final t in report.biggest)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.category),
            subtitle: Text(formatDateShort(t.time)),
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  formatRupiah(t.amount),
                  style: themeData.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _percentPart(t.amount, report.expense),
                  style: themeData.textTheme.labelMedium,
                ),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Ubah transaksi'),
                builder: (_) =>
                    AddTransactionPage(transactionId: t.transactionId),
              ),
            ),
          ),
      ],
    );
  }
}

/// Trend bar graph. Period up to 31 days using daily bars, period
/// longer using monthly bars to keep it readable.
class _GraphTrend extends StatelessWidget {
  const _GraphTrend({required this.point});

  final List<PointTrend> point;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final monthly = point.first.monthly;
    final format = DateFormat(monthly ? 'MMM' : 'd/M', kLocaleId);
    final maximum = point.fold<int>(
      1,
      (value, t) => t.outflow > value ? t.outflow : value,
    );

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maximum * 1.2,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, stem, _) => BarTooltipItem(
              formatRupiah(stem.toY.round()),
              themeData.textTheme.bodySmall ?? const TextStyle(),
            ),
          ),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= point.length) {
                  return const SizedBox.shrink();
                }
                // The labels of each bar will accumulate over a long period.
                final step = (point.length / 6).ceil();
                if (index % step != 0) return const SizedBox.shrink();
                return Text(
                  format.format(point[index].date),
                  style: themeData.textTheme.labelSmall,
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < point.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: point[i].outflow.toDouble(),
                  width: point.length > 20 ? 6 : 12,
                  color: themeData.colorScheme.error,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Period pills. Replaces a ChoiceChip that is too tall for the lineup
/// seven choices.
class _PilPeriod extends StatelessWidget {
  const _PilPeriod({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm,
        ),
        // Without `alignment`, the Container does not expand along the rest of the line,
        // so that the pills can be lined up tightly inside the Wrap.
        decoration: BoxDecoration(
          color: active
              ? themeData.colorScheme.primaryContainer
              : themeData.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(
            color: active
                ? themeData.colorScheme.primary
                : themeData.colorScheme.outline,
          ),
        ),
        child: Text(
          label,
          style: themeData.textTheme.labelMedium?.copyWith(
            color: active
                ? themeData.colorScheme.primary
                : themeData.colorScheme.onSurfaceVariant,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _NumberCard extends StatelessWidget {
  const _NumberCard({
    required this.label,
    required this.value,
    required this.color,
    this.description,
  });

  final String label;
  final int value;
  final Color color;

  /// One explanatory line below the number, e.g. "12 calendar days".
  final String? description;

  @override
  Widget build(BuildContext context) => _Metric(
    label: label,
    value: formatRupiah(value),
    color: color,
    description: description,
  );
}

/// One metric card: small label, large value, short description.
///
/// Used all the numbers in the summary for padding, label size, size
/// the value, and height of the cards are always the same; the only difference is in the content.
class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    this.description,
  });

  final String label;
  final String value;
  final Color color;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: themeData.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: themeData.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: themeData.textTheme.labelMedium),
          const SizedBox(height: Spacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: themeData.textTheme.titleLarge?.copyWith(color: color),
            ),
          ),
          if (description != null) ...[
            const SizedBox(height: Spacing.xs),
            Text(description!, style: themeData.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Percentage of share to total, with "<1%" for small values.
///
/// Rounding 0.4% to "0%" makes the obvious categories that exist visible
/// like having no expenses.
String _percentPart(int part, int total) {
  if (total <= 0) return '0%';
  final percent = part / total * 100;
  if (percent > 0 && percent < 1) return '<1%';
  return '${percent.round()}%';
}

/// Graphic slice color.
///
/// Categories can have free colors for their icons, but donuts and legends
/// Use one ramp from the application palette so the report doesn't exit
/// identity of green and clay.
Color _colorGraph(ThemeData themeData, int index) {
  const bright = [0xFF17513C, 0xFFB4553C, 0xFF2A8462, 0xFF7FA890, 0xFF4C7A6E];
  const dark = [0xFF8FB59A, 0xFFE0A18F, 0xFF6FA383, 0xFFB7C9BE, 0xFF4C7A6E];
  final palet = themeData.brightness == Brightness.dark ? dark : bright;
  return Color(palet[index % palet.length]);
}
