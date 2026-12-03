import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../data/report_repository.dart';
import '../domain/laporan.dart';
import '../domain/periode.dart';

final _periodeProvider = StateProvider.autoDispose<PeriodeLaporan>(
  (ref) => PeriodeLaporan.bulanIni,
);

final _filterProvider = StateProvider.autoDispose<FilterLaporan>(
  (ref) => const FilterLaporan(),
);

/// Rentang pilihan pengguna untuk mode [PeriodeLaporan.khusus].
final _khususProvider = StateProvider.autoDispose<RentangPeriode?>(
  (ref) => null,
);

final _laporanProvider = FutureProvider.autoDispose<Laporan>((ref) async {
  final periode = ref.watch(_periodeProvider);
  final filter = ref.watch(_filterProvider);
  final khusus = ref.watch(_khususProvider);
  // Angka laporan dihitung sekali jalan, jadi tanpa penanda revisi ini laporan
  // yang sudah tampil tetap memakai data saat pertama dibuka. Tab Laporan tidak
  // pernah dilepas selama aplikasi hidup (IndexedStack), sehingga tanpa pemicu
  // ini angka basi bertahan sampai pengguna mengganti periode.
  await ref.watch(revisiLaporanProvider.future);
  final repo = await ref.watch(reportRepositoryProvider.future);

  return repo.hitung(
    rentang: hitungRentang(periode, khusus: khusus),
    filter: filter,
  );
});

/// Laporan keuangan: ringkasan angka, perbandingan periode, donut kategori,
/// tren, dan pengeluaran terbesar.
class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final periode = ref.watch(_periodeProvider);
    final filter = ref.watch(_filterProvider);
    final khusus = ref.watch(_khususProvider);
    final laporan = ref.watch(_laporanProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          IconButton(
            onPressed: () => _bukaFilter(context, ref),
            icon: Badge(
              isLabelVisible: !filter.kosong,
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
            // Tiga periode yang paling sering dipakai tampil langsung; sisanya
            // lewat satu pil "Lainnya" agar deretan tidak pecah 4+3 dengan tepi
            // kanan menggantung.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, p) in const [
                    PeriodeLaporan.hariIni,
                    PeriodeLaporan.tujuhHari,
                    PeriodeLaporan.bulanIni,
                  ].indexed) ...[
                    if (i > 0) const SizedBox(width: Spacing.sm),
                    _PilPeriode(
                      label: p.label,
                      aktif: periode == p,
                      onTap: () => _pilihPeriode(context, ref, p),
                    ),
                  ],
                  const SizedBox(width: Spacing.sm),
                  _PilPeriode(
                    label: _periodeTambahan(periode)
                        ? periode.label
                        : 'Lainnya',
                    aktif: _periodeTambahan(periode),
                    onTap: () => _pilihPeriodeTambahan(context, ref, periode),
                  ),
                ],
              ),
            ),
          ),
          if (periode == PeriodeLaporan.khusus && khusus != null)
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
                  '${formatTanggalPendek(khusus.awal)} – '
                  '${formatTanggalPendek(khusus.akhir)}'
                  '  ·  ubah',
                  style: tema.textTheme.labelSmall,
                ),
              ),
            ),
          if (!filter.kosong)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.sm,
                Spacing.lg,
                0,
              ),
              child: _ChipFilterAktif(filter: filter, ref: ref),
            ),
          Expanded(
            child: laporan.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Text(
                  'Laporan tidak dapat dihitung.',
                  style: tema.textTheme.bodySmall,
                ),
              ),
              data: (data) {
                if (data.kosong) {
                  // Keadaan kosong ditaruh di tengah sisa ruang supaya halaman
                  // tidak menyisakan separuh layar kosong di bawah.
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.lg),
                      child: KosongSeksi(
                        ikon: Icons.bar_chart_outlined,
                        judul: 'Belum ada transaksi',
                        keterangan:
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
                  children: [_IsiLaporan(laporan: data)],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static bool _periodeTambahan(PeriodeLaporan periode) => const [
    PeriodeLaporan.bulanLalu,
    PeriodeLaporan.tigaBulan,
    PeriodeLaporan.duaBelasBulan,
    PeriodeLaporan.khusus,
  ].contains(periode);

  /// Memilih periode di luar tiga preset utama.
  Future<void> _pilihPeriodeTambahan(
    BuildContext context,
    WidgetRef ref,
    PeriodeLaporan aktif,
  ) async {
    final pilihan = await showModalBottomSheet<PeriodeLaporan>(
      context: context,
      builder: (konteks) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in const [
              PeriodeLaporan.bulanLalu,
              PeriodeLaporan.tigaBulan,
              PeriodeLaporan.duaBelasBulan,
              PeriodeLaporan.khusus,
            ])
              ListTile(
                title: Text(p.label),
                trailing: p == aktif ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(konteks, p),
              ),
          ],
        ),
      ),
    );
    if (pilihan == null || !context.mounted) return;
    await _pilihPeriode(context, ref, pilihan);
  }

  /// Periode khusus menuntut dua tanggal, jadi picker dibuka lebih dulu.
  /// Bila pengguna membatalkan, periode sebelumnya tetap dipakai.
  Future<void> _pilihPeriode(
    BuildContext context,
    WidgetRef ref,
    PeriodeLaporan periode,
  ) async {
    if (periode != PeriodeLaporan.khusus) {
      ref.read(_periodeProvider.notifier).state = periode;
      return;
    }

    final sekarang = awalHari(DateTime.now());
    final rentangLama = ref.read(_khususProvider);
    final terpilih = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: sekarang,
      initialDateRange: rentangLama == null
          ? DateTimeRange(
              start: sekarang.subtract(const Duration(days: 29)),
              end: sekarang,
            )
          : DateTimeRange(start: rentangLama.awal, end: rentangLama.akhir),
      locale: const Locale('id', 'ID'),
    );
    if (terpilih == null || !context.mounted) return;

    ref.read(_khususProvider.notifier).state = RentangPeriode(
      awal: awalHari(terpilih.start),
      akhir: akhirHari(terpilih.end),
    );
    ref.read(_periodeProvider.notifier).state = PeriodeLaporan.khusus;
  }

  Future<void> _bukaFilter(BuildContext context, WidgetRef ref) async {
    final awal = ref.read(_filterProvider);
    var tipe = awal.tipe;
    var wallet = awal.walletId;
    final kategori = {...awal.categoryIds};

    final tersimpan = await showModalBottomSheet<FilterLaporan>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (konteks) => StatefulBuilder(
        builder: (konteks, setState) {
          final dompet = ref.watch(dompetSemuaProvider);
          final daftarKategori = ref.watch(kategoriSemuaProvider);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              Spacing.lg,
              0,
              Spacing.lg,
              MediaQuery.of(konteks).viewInsets.bottom + Spacing.lg,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Filter',
                    style: Theme.of(konteks).textTheme.titleMedium,
                  ),
                  const SizedBox(height: Spacing.md),
                  Text('Tipe', style: Theme.of(konteks).textTheme.labelMedium),
                  const SizedBox(height: Spacing.xs),
                  Wrap(
                    spacing: Spacing.sm,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        selected: tipe == null,
                        onSelected: (_) => setState(() => tipe = null),
                      ),
                      for (final t in ['pengeluaran', 'pemasukan'])
                        ChoiceChip(
                          label: Text(
                            t == 'pengeluaran' ? 'Pengeluaran' : 'Pemasukan',
                          ),
                          selected: tipe == t,
                          onSelected: (_) => setState(() => tipe = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    'Dompet',
                    style: Theme.of(konteks).textTheme.labelMedium,
                  ),
                  const SizedBox(height: Spacing.xs),
                  dompet.maybeWhen(
                    data: (daftar) => Wrap(
                      spacing: Spacing.sm,
                      runSpacing: Spacing.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('Semua'),
                          selected: wallet == null,
                          onSelected: (_) => setState(() => wallet = null),
                        ),
                        for (final d in daftar)
                          ChoiceChip(
                            label: Text(d.nama),
                            selected: wallet == d.id,
                            onSelected: (_) => setState(() => wallet = d.id),
                          ),
                      ],
                    ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    'Kategori',
                    style: Theme.of(konteks).textTheme.labelMedium,
                  ),
                  const SizedBox(height: Spacing.xs),
                  daftarKategori.maybeWhen(
                    data: (daftar) => Wrap(
                      spacing: Spacing.sm,
                      runSpacing: Spacing.sm,
                      children: [
                        for (final k in daftar)
                          FilterChip(
                            label: Text(k.nama),
                            selected: kategori.contains(k.id),
                            onSelected: (pilih) => setState(() {
                              if (pilih) {
                                kategori.add(k.id);
                              } else {
                                kategori.remove(k.id);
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
                            tipe = null;
                            wallet = null;
                            kategori.clear();
                          }),
                          child: const Text('Bersihkan'),
                        ),
                      ),
                      const SizedBox(width: Spacing.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(
                            konteks,
                            FilterLaporan(
                              walletId: wallet,
                              tipe: tipe,
                              categoryIds: kategori.toList(),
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
    );

    if (tersimpan != null) {
      ref.read(_filterProvider.notifier).state = tersimpan;
    }
  }
}

/// Ringkasan filter aktif dalam bentuk chip yang bisa dilepas satu per satu.
class _ChipFilterAktif extends StatelessWidget {
  const _ChipFilterAktif({required this.filter, required this.ref});

  final FilterLaporan filter;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    void ubah(FilterLaporan baru) =>
        ref.read(_filterProvider.notifier).state = baru;

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      children: [
        if (filter.tipe != null)
          InputChip(
            label: Text(
              filter.tipe == 'pengeluaran' ? 'Pengeluaran' : 'Pemasukan',
            ),
            onDeleted: () => ubah(
              FilterLaporan(
                walletId: filter.walletId,
                categoryIds: filter.categoryIds,
              ),
            ),
          ),
        if (filter.walletId != null)
          InputChip(
            label: const Text('Satu dompet'),
            onDeleted: () => ubah(
              FilterLaporan(tipe: filter.tipe, categoryIds: filter.categoryIds),
            ),
          ),
        if (filter.categoryIds.isNotEmpty)
          InputChip(
            label: Text('${filter.categoryIds.length} kategori'),
            onDeleted: () => ubah(
              FilterLaporan(tipe: filter.tipe, walletId: filter.walletId),
            ),
          ),
      ],
    );
  }
}

class _IsiLaporan extends StatelessWidget {
  const _IsiLaporan({required this.laporan});

  final Laporan laporan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final persen = laporan.perubahanPersen;
    final tabungan = laporan.tingkatTabungan;
    final satuHari = laporan.jumlahHari <= 1;
    final kategoriLain = laporan.perKategori.length > 5
        ? laporan.perKategori
              .skip(5)
              .fold<int>(0, (jumlah, k) => jumlah + k.total)
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Angka(
                label: 'Pemasukan',
                nilai: laporan.pemasukan,
                warna: tema.colorScheme.secondary,
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: _Angka(
                label: 'Pengeluaran',
                nilai: laporan.pengeluaran,
                warna: tema.colorScheme.error,
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        // Dua baris berisi dua kartu, bukan satu kartu lebar yang memutus
        // irama. Sisa uang tidak diulang: total saldo sudah ada di Beranda,
        // dan yang lebih informatif adalah porsinya terhadap pemasukan.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Metrik(
                  label: 'Tingkat tabungan',
                  nilai: tabungan == null ? '—' : '$tabungan%',
                  warna: tabungan == null
                      ? tema.colorScheme.onSurfaceVariant
                      : (tabungan < 0
                            ? tema.colorScheme.error
                            : tema.colorScheme.primary),
                  keterangan: tabungan == null
                      ? 'Tanpa pemasukan'
                      : (tabungan < 0
                            ? 'Melebihi pemasukan'
                            : 'Dari pemasukan'),
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: _Angka(
                  label: 'Rata-rata/transaksi',
                  nilai: laporan.rataPerTransaksi ?? 0,
                  warna: tema.colorScheme.onSurfaceVariant,
                  keterangan: laporan.jumlahPengeluaran == 0
                      ? 'Belum ada pengeluaran'
                      : '${laporan.jumlahPengeluaran} transaksi',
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
                child: _Angka(
                  // Satu hari tidak punya rata-rata harian yang berguna:
                  // angkanya sama dengan total. Pengeluaran terbesar lebih
                  // memberi tahu ke mana uang pergi.
                  label: satuHari ? 'Pengeluaran terbesar' : 'Rata-rata/hari',
                  nilai: satuHari
                      ? (laporan.terbesar.isEmpty
                            ? 0
                            : laporan.terbesar.first.nominal)
                      : laporan.rataHarian,
                  warna: tema.colorScheme.onSurfaceVariant,
                  keterangan: satuHari
                      ? (laporan.terbesar.isEmpty
                            ? 'Belum ada pengeluaran'
                            : laporan.terbesar.first.kategori)
                      : '${laporan.jumlahHari} hari kalender',
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(Spacing.md),
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(Radii.kontrol),
                    border: Border.all(color: tema.colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Transaksi', style: tema.textTheme.labelMedium),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        '${laporan.jumlahTransaksi}',
                        style: tema.textTheme.titleLarge,
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        persen == null
                            ? 'Belum ada pembanding'
                            : '${persen > 0 ? '+' : ''}$persen% '
                                  'vs periode lalu',
                        style: tema.textTheme.labelMedium?.copyWith(
                          // Pengeluaran naik = peringatan; turun = kabar baik.
                          color: persen == null
                              ? tema.colorScheme.onSurfaceVariant
                              : (persen > 0
                                    ? tema.colorScheme.error
                                    : tema.colorScheme.secondary),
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
        if (laporan.perKategori.isNotEmpty) ...[
          Text('Pengeluaran per kategori', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.md),
          SizedBox(
            height: 180,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 48,
                sections: [
                  for (final (i, k) in laporan.perKategori.take(5).indexed)
                    PieChartSectionData(
                      value: k.total.toDouble(),
                      color: _warnaGrafik(tema, i),
                      radius: 32,
                      showTitle: false,
                    ),
                  if (laporan.perKategori.length > 5)
                    PieChartSectionData(
                      value: laporan.perKategori
                          .skip(5)
                          .fold<int>(0, (jumlah, k) => jumlah + k.total)
                          .toDouble(),
                      color: tema.colorScheme.outlineVariant,
                      radius: 32,
                      showTitle: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.md),
          for (final (i, k) in laporan.perKategori.take(5).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.xs),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _warnaGrafik(tema, i),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(child: Text(k.nama)),
                  Text(
                    '${formatRupiah(k.total)}  '
                    '(${_persenBagian(k.total, laporan.pengeluaran)})',
                    style: tema.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          if (kategoriLain > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.xs),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: tema.colorScheme.outlineVariant,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  const Expanded(child: Text('Kategori lain')),
                  Text(
                    '${formatRupiah(kategoriLain)}  '
                    '(${_persenBagian(kategoriLain, laporan.pengeluaran)})',
                    style: tema.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          const SizedBox(height: Spacing.xl),
        ],
        if (laporan.tren.isNotEmpty) ...[
          // Hanya pengeluaran yang digrafikkan. Pemasukan bisa puluhan kali
          // lebih besar dari pengeluaran, dan menaruh keduanya pada satu skala
          // membuat batang pengeluaran nyaris tak terlihat.
          Text('Tren pengeluaran', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.md),
          SizedBox(height: 180, child: _GrafikTren(titik: laporan.tren)),
          const SizedBox(height: Spacing.xl),
        ],
        Text('Pengeluaran terbesar', style: tema.textTheme.titleMedium),
        const SizedBox(height: Spacing.sm),
        for (final t in laporan.terbesar)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.kategori),
            subtitle: Text(formatTanggalPendek(t.waktu)),
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  formatRupiah(t.nominal),
                  style: tema.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _persenBagian(t.nominal, laporan.pengeluaran),
                  style: tema.textTheme.labelMedium,
                ),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'Ubah transaksi'),
                builder: (_) => AddTransactionPage(transaksiId: t.transaksiId),
              ),
            ),
          ),
      ],
    );
  }
}

/// Grafik batang tren. Periode sampai 31 hari memakai batang harian, periode
/// lebih panjang memakai batang bulanan supaya tetap terbaca.
class _GrafikTren extends StatelessWidget {
  const _GrafikTren({required this.titik});

  final List<TitikTren> titik;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bulanan = titik.first.bulanan;
    final format = DateFormat(bulanan ? 'MMM' : 'd/M', kLocaleId);
    final maksimum = titik.fold<int>(
      1,
      (nilai, t) => t.keluar > nilai ? t.keluar : nilai,
    );

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maksimum * 1.2,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (grup, _, batang, _) => BarTooltipItem(
              formatRupiah(batang.toY.round()),
              tema.textTheme.bodySmall ?? const TextStyle(),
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
              getTitlesWidget: (nilai, meta) {
                final indeks = nilai.toInt();
                if (indeks < 0 || indeks >= titik.length) {
                  return const SizedBox.shrink();
                }
                // Label tiap batang akan bertumpuk untuk periode panjang.
                final langkah = (titik.length / 6).ceil();
                if (indeks % langkah != 0) return const SizedBox.shrink();
                return Text(
                  format.format(titik[indeks].tanggal),
                  style: tema.textTheme.labelSmall,
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < titik.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: titik[i].keluar.toDouble(),
                  width: titik.length > 20 ? 6 : 12,
                  color: tema.colorScheme.error,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Pil periode. Menggantikan ChoiceChip yang terlalu tinggi untuk deretan
/// tujuh pilihan.
class _PilPeriode extends StatelessWidget {
  const _PilPeriode({
    required this.label,
    required this.aktif,
    required this.onTap,
  });

  final String label;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.kontrol),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm,
        ),
        // Tanpa `alignment`, Container tidak melebar mengikuti sisa baris,
        // sehingga pil bisa berderet rapat di dalam Wrap.
        decoration: BoxDecoration(
          color: aktif
              ? tema.colorScheme.primaryContainer
              : tema.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.kontrol),
          border: Border.all(
            color: aktif ? tema.colorScheme.primary : tema.colorScheme.outline,
          ),
        ),
        child: Text(
          label,
          style: tema.textTheme.labelMedium?.copyWith(
            color: aktif
                ? tema.colorScheme.primary
                : tema.colorScheme.onSurfaceVariant,
            fontWeight: aktif ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({
    required this.label,
    required this.nilai,
    required this.warna,
    this.keterangan,
  });

  final String label;
  final int nilai;
  final Color warna;

  /// Satu baris penjelas di bawah angka, mis. "12 hari kalender".
  final String? keterangan;

  @override
  Widget build(BuildContext context) => _Metrik(
    label: label,
    nilai: formatRupiah(nilai),
    warna: warna,
    keterangan: keterangan,
  );
}

/// Satu kartu metrik: label kecil, nilai besar, keterangan pendek.
///
/// Dipakai semua angka di ringkasan supaya padding, ukuran label, ukuran
/// nilai, dan tinggi kartu selalu sama; perbedaan hanya pada isinya.
class _Metrik extends StatelessWidget {
  const _Metrik({
    required this.label,
    required this.nilai,
    required this.warna,
    this.keterangan,
  });

  final String label;
  final String nilai;
  final Color warna;
  final String? keterangan;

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
              nilai,
              style: tema.textTheme.titleLarge?.copyWith(color: warna),
            ),
          ),
          if (keterangan != null) ...[
            const SizedBox(height: Spacing.xs),
            Text(keterangan!, style: tema.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Persentase bagian terhadap total, dengan "<1%" untuk nilai kecil.
///
/// Membulatkan 0,4% menjadi "0%" membuat kategori yang jelas ada terlihat
/// seperti tidak punya pengeluaran.
String _persenBagian(int bagian, int total) {
  if (total <= 0) return '0%';
  final persen = bagian / total * 100;
  if (persen > 0 && persen < 1) return '<1%';
  return '${persen.round()}%';
}

/// Warna irisan grafik.
///
/// Kategori boleh punya warna bebas untuk ikonnya, tetapi donut dan legendanya
/// memakai satu ramp dari palet aplikasi supaya laporan tidak keluar dari
/// identitas hijau dan tanah liat.
Color _warnaGrafik(ThemeData tema, int indeks) {
  const terang = [0xFF17513C, 0xFFB4553C, 0xFF2A8462, 0xFF7FA890, 0xFF4C7A6E];
  const gelap = [0xFF8FB59A, 0xFFE0A18F, 0xFF6FA383, 0xFFB7C9BE, 0xFF4C7A6E];
  final palet = tema.brightness == Brightness.dark ? gelap : terang;
  return Color(palet[indeks % palet.length]);
}
