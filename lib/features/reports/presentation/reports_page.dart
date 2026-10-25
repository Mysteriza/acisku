import 'package:fl_chart/fl_chart.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';

typedef _Ringkasan = ({
  int masuk,
  int keluar,
  int jumlah,
  List<({String nama, int total, int warna})> perKategori,
  List<({String kategori, int nominal, DateTime waktu})> terbesar,
});

final _periodeProvider = StateProvider.autoDispose<int>((ref) => 0);

final _laporanProvider = FutureProvider.autoDispose<_Ringkasan>((ref) async {
  final indeks = ref.watch(_periodeProvider);
  final db = await ref.watch(appDatabaseProvider.future);

  final sekarang = DateTime.now();
  final (awal, akhir) = switch (indeks) {
    0 => (DateTime(sekarang.year, sekarang.month), sekarang),
    1 => (
        DateTime(sekarang.year, sekarang.month - 1),
        DateTime(sekarang.year, sekarang.month, 0, 23, 59, 59),
      ),
    2 => (
        DateTime(sekarang.year, sekarang.month, sekarang.day)
            .subtract(const Duration(days: 6)),
        sekarang,
      ),
    _ => (DateTime(sekarang.year, sekarang.month - 11), sekarang),
  };

  final a = awal.millisecondsSinceEpoch;
  final b = akhir.millisecondsSinceEpoch;

  final total = await db.customSelect(
    '''
SELECT
  COALESCE(SUM(CASE WHEN tipe='pemasukan' THEN nominal ELSE 0 END),0) AS masuk,
  COALESCE(SUM(CASE WHEN tipe='pengeluaran' THEN nominal ELSE 0 END),0) AS keluar,
  COUNT(*) AS jumlah
FROM transactions
WHERE dihapus_pada IS NULL AND terjadi_pada BETWEEN ? AND ?
''',
    variables: [Variable.withInt(a), Variable.withInt(b)],
  ).getSingle();

  final kategori = await db.customSelect(
    '''
SELECT c.nama AS nama, c.warna AS warna, SUM(t.nominal) AS total
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE t.dihapus_pada IS NULL AND t.tipe='pengeluaran' AND t.terjadi_pada BETWEEN ? AND ?
GROUP BY c.id
ORDER BY total DESC
''',
    variables: [Variable.withInt(a), Variable.withInt(b)],
  ).get();

  final terbesar = await db.customSelect(
    '''
SELECT c.nama AS kategori, t.nominal AS nominal, t.terjadi_pada AS waktu
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE t.dihapus_pada IS NULL AND t.tipe='pengeluaran' AND t.terjadi_pada BETWEEN ? AND ?
ORDER BY t.nominal DESC
LIMIT 5
''',
    variables: [Variable.withInt(a), Variable.withInt(b)],
  ).get();

  return (
    masuk: total.read<int>('masuk'),
    keluar: total.read<int>('keluar'),
    jumlah: total.read<int>('jumlah'),
    perKategori: kategori
        .map(
          (r) => (
            nama: r.read<String>('nama'),
            total: r.read<int>('total'),
            warna: r.read<int>('warna'),
          ),
        )
        .toList(),
    terbesar: terbesar
        .map(
          (r) => (
            kategori: r.read<String>('kategori'),
            nominal: r.read<int>('nominal'),
            waktu: DateTime.fromMillisecondsSinceEpoch(r.read<int>('waktu')),
          ),
        )
        .toList(),
  );
});

/// Laporan keuangan dengan filter periode, donut kategori, dan pengeluaran
/// terbesar.
class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  static const _label = ['Bulan ini', 'Bulan lalu', '7 hari', '12 bulan'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final indeks = ref.watch(_periodeProvider);
    final laporan = ref.watch(_laporanProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          0,
          Spacing.lg,
          Spacing.xxl,
        ),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _label.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: Spacing.sm),
                    child: ChoiceChip(
                      label: Text(_label[i]),
                      selected: indeks == i,
                      onSelected: (_) =>
                          ref.read(_periodeProvider.notifier).state = i,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.lg),
          laporan.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Text('Laporan tidak dapat dihitung.'),
            data: (data) {
              if (data.jumlah == 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.xxl),
                  child: Center(
                    child: Text(
                      'Belum ada transaksi pada periode ini.',
                      style: tema.textTheme.bodySmall,
                    ),
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _Angka(
                          label: 'Pemasukan',
                          nilai: data.masuk,
                          warna: tema.colorScheme.secondary,
                        ),
                      ),
                      const SizedBox(width: Spacing.md),
                      Expanded(
                        child: _Angka(
                          label: 'Pengeluaran',
                          nilai: data.keluar,
                          warna: tema.colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  _Angka(
                    label: 'Selisih',
                    nilai: data.masuk - data.keluar,
                    warna: tema.colorScheme.onSurface,
                  ),
                  const SizedBox(height: Spacing.xl),
                  if (data.perKategori.isNotEmpty) ...[
                    Text('Pengeluaran per kategori',
                        style: tema.textTheme.titleMedium),
                    const SizedBox(height: Spacing.md),
                    SizedBox(
                      height: 180,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 48,
                          sections: [
                            for (final k in data.perKategori.take(6))
                              PieChartSectionData(
                                value: k.total.toDouble(),
                                color: Color(k.warna),
                                radius: 32,
                                showTitle: false,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                    for (final k in data.perKategori.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: Spacing.xs),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(k.warna),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: Spacing.sm),
                            Expanded(child: Text(k.nama)),
                            Text(
                              '${formatRupiah(k.total)}  '
                              '(${(k.total / data.keluar * 100).toStringAsFixed(0)}%)',
                              style: tema.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: Spacing.xl),
                  ],
                  Text('Pengeluaran terbesar', style: tema.textTheme.titleMedium),
                  const SizedBox(height: Spacing.sm),
                  for (final t in data.terbesar)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t.kategori),
                      subtitle: Text(formatTanggalPendek(t.waktu)),
                      trailing: Text(formatRupiah(t.nominal)),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({
    required this.label,
    required this.nilai,
    required this.warna,
  });

  final String label;
  final int nilai;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.kontrol),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: tema.textTheme.labelMedium),
          const SizedBox(height: Spacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(nilai),
              style: tema.textTheme.titleLarge?.copyWith(color: warna),
            ),
          ),
        ],
      ),
    );
  }
}
