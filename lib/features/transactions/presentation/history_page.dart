import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/tables.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../data/transaction_repository.dart';
import 'add_transaction_page.dart';
import 'transaction_tile.dart';

/// Jumlah baris yang dimuat sekali jalan saat menelusuri hasil pencarian.
const int _ukuranHalaman = 50;

/// Filter riwayat. Semua `null`/kosong berarti tanpa filter.
class FilterRiwayat {
  const FilterRiwayat({
    this.kata = '',
    this.tipe,
    this.walletId,
    this.categoryIds = const [],
    this.minNominal,
    this.maxNominal,
  });

  final String kata;
  final String? tipe;
  final String? walletId;
  final List<String> categoryIds;
  final int? minNominal;
  final int? maxNominal;

  /// Saat filter aktif, daftar per hari diganti hasil pencarian lintas tanggal.
  bool get aktif =>
      kata.trim().isNotEmpty ||
      tipe != null ||
      walletId != null ||
      categoryIds.isNotEmpty ||
      minNominal != null ||
      maxNominal != null;

  int get jumlahFilter => [
    tipe != null,
    walletId != null,
    categoryIds.isNotEmpty,
    minNominal != null || maxNominal != null,
  ].where((aktif) => aktif).length;

  bool get adaNominal => minNominal != null || maxNominal != null;
}

final _filterProvider = StateProvider.autoDispose<FilterRiwayat>(
  (ref) => const FilterRiwayat(),
);

final _batasProvider = StateProvider.autoDispose<int>((ref) => _ukuranHalaman);

final _hasilProvider = StreamProvider.autoDispose<List<BarisTransaksi>>((ref) {
  final filter = ref.watch(_filterProvider);
  final batas = ref.watch(_batasProvider);
  final repo = ref.watch(transactionRepositoryProvider);

  return repo.when(
    data: (r) => r.cari(
      kata: filter.kata,
      tipe: filter.tipe,
      walletId: filter.walletId,
      categoryIds: filter.categoryIds,
      minNominal: filter.minNominal,
      maxNominal: filter.maxNominal,
      limit: batas,
    ),
    loading: () => const Stream.empty(),
    error: (_, _) => Stream.value(const <BarisTransaksi>[]),
  );
});

/// Tanggal transaksi paling awal, dipakai sebagai batas geser hari.
final _terawalProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  final repo = await ref.watch(transactionRepositoryProvider.future);
  return repo.tanggalTerawal();
});

/// Riwayat transaksi.
///
/// Dua mode: geser per hari (bawaan) dan hasil pencarian lintas tanggal saat
/// ada kata kunci atau filter.
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _cari = TextEditingController();
  final _gulir = ScrollController();
  Timer? _jedaCari;

  @override
  void initState() {
    super.initState();
    _gulir.addListener(_muatLagiBilaDiUjung);
  }

  @override
  void dispose() {
    _jedaCari?.cancel();
    _gulir.dispose();
    _cari.dispose();
    super.dispose();
  }

  /// Setiap ketukan tidak memicu query; tunggu 250 ms sejak ketukan terakhir.
  void _kataBerubah(String nilai) {
    _jedaCari?.cancel();
    _jedaCari = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      final lama = ref.read(_filterProvider);
      ref.read(_filterProvider.notifier).state = FilterRiwayat(
        kata: nilai,
        tipe: lama.tipe,
        walletId: lama.walletId,
        categoryIds: lama.categoryIds,
        minNominal: lama.minNominal,
        maxNominal: lama.maxNominal,
      );
      ref.read(_batasProvider.notifier).state = _ukuranHalaman;
    });
  }

  void _muatLagiBilaDiUjung() {
    if (!_gulir.hasClients) return;
    final posisi = _gulir.position;
    if (posisi.pixels < posisi.maxScrollExtent - 200) return;
    ref.read(_batasProvider.notifier).state += _ukuranHalaman;
  }

  Future<void> _bukaFilter() async {
    final awal = ref.read(_filterProvider);
    var tipe = awal.tipe;
    var wallet = awal.walletId;
    final kategori = {...awal.categoryIds};
    final bawah = TextEditingController(
      text: awal.minNominal == null
          ? ''
          : formatRupiah(awal.minNominal!, denganSimbol: false),
    );
    final atas = TextEditingController(
      text: awal.maxNominal == null
          ? ''
          : formatRupiah(awal.maxNominal!, denganSimbol: false),
    );

    final hasil = await showModalBottomSheet<FilterRiwayat>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (konteks) => StatefulBuilder(
        builder: (konteks, setState) {
          final dompet = ref.watch(dompetSemuaProvider);
          final daftarKategori = ref.watch(kategoriSemuaProvider);
          final tema = Theme.of(konteks);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              Spacing.lg,
              0,
              Spacing.lg,
              MediaQuery.of(konteks).viewInsets.bottom + Spacing.lg,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Filter', style: tema.textTheme.titleMedium),
                  const SizedBox(height: Spacing.md),
                  Text('Tipe', style: tema.textTheme.labelMedium),
                  const SizedBox(height: Spacing.xs),
                  Wrap(
                    spacing: Spacing.sm,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        selected: tipe == null,
                        onSelected: (_) => setState(() => tipe = null),
                      ),
                      ChoiceChip(
                        label: const Text('Pengeluaran'),
                        selected: tipe == TipeTransaksi.pengeluaran,
                        onSelected: (_) =>
                            setState(() => tipe = TipeTransaksi.pengeluaran),
                      ),
                      ChoiceChip(
                        label: const Text('Pemasukan'),
                        selected: tipe == TipeTransaksi.pemasukan,
                        onSelected: (_) =>
                            setState(() => tipe = TipeTransaksi.pemasukan),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                  Text('Dompet', style: tema.textTheme.labelMedium),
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
                  Text('Kategori', style: tema.textTheme.labelMedium),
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
                  const SizedBox(height: Spacing.md),
                  Text('Rentang nominal', style: tema.textTheme.labelMedium),
                  const SizedBox(height: Spacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: bawah,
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
                          controller: atas,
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
                            tipe = null;
                            wallet = null;
                            kategori.clear();
                            bawah.clear();
                            atas.clear();
                          }),
                          child: const Text('Bersihkan'),
                        ),
                      ),
                      const SizedBox(width: Spacing.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(
                            konteks,
                            FilterRiwayat(
                              kata: ref.read(_filterProvider).kata,
                              tipe: tipe,
                              walletId: wallet,
                              categoryIds: kategori.toList(),
                              minNominal: parseRupiah(bawah.text),
                              maxNominal: parseRupiah(atas.text),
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

    bawah.dispose();
    atas.dispose();

    if (hasil == null) return;
    ref.read(_filterProvider.notifier).state = hasil;
    ref.read(_batasProvider.notifier).state = _ukuranHalaman;
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_filterProvider);
    final terawal = ref.watch(_terawalProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          IconButton(
            onPressed: _bukaFilter,
            tooltip: 'Filter',
            icon: Badge(
              isLabelVisible: filter.jumlahFilter > 0,
              label: Text('${filter.jumlahFilter}'),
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
              controller: _cari,
              decoration: InputDecoration(
                hintText: 'Cari catatan, kategori, atau dompet',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _cari.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Bersihkan pencarian',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _cari.clear();
                          _kataBerubah('');
                        },
                      ),
              ),
              onChanged: _kataBerubah,
            ),
          ),
          if (filter.aktif)
            Expanded(child: _HasilPencarian(gulir: _gulir))
          else
            Expanded(
              child: terawal.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) =>
                    const Center(child: Text('Riwayat tidak dapat dimuat.')),
                data: (awal) => _PagerHarian(
                  awal: awal == null
                      ? awalHari(DateTime.now())
                      : awalHari(awal),
                  adaData: awal != null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Mode bawaan: satu hari per halaman, geser kiri/kanan atau pakai panah.
class _PagerHarian extends StatefulWidget {
  const _PagerHarian({required this.awal, required this.adaData});

  final DateTime awal;
  final bool adaData;

  @override
  State<_PagerHarian> createState() => _PagerHarianState();
}

class _PagerHarianState extends State<_PagerHarian> {
  late PageController _pager;
  late int _indeks;
  late int _total;

  @override
  void initState() {
    super.initState();
    _hitungUlang(pindahKeTerakhir: true);
  }

  @override
  void didUpdateWidget(covariant _PagerHarian lama) {
    super.didUpdateWidget(lama);
    final totalBaru = _hitungTotal();
    if (totalBaru != _total || lama.awal != widget.awal) {
      _pager.dispose();
      _hitungUlang(pindahKeTerakhir: true);
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  int _hitungTotal() => selisihHari(widget.awal, awalHari(DateTime.now())) + 1;

  void _hitungUlang({required bool pindahKeTerakhir}) {
    _total = _hitungTotal().clamp(1, 100000);
    _indeks = pindahKeTerakhir ? _total - 1 : _indeks.clamp(0, _total - 1);
    _pager = PageController(initialPage: _indeks);
  }

  DateTime get _hari => widget.awal.add(Duration(days: _indeks));

  void _pindah(int delta) {
    final target = (_indeks + delta).clamp(0, _total - 1);
    if (target == _indeks) return;
    _pager.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _pilihTanggal() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _hari,
      firstDate: widget.awal,
      lastDate: awalHari(DateTime.now()),
      locale: const Locale('id', 'ID'),
    );
    if (dipilih == null || !mounted) return;
    final indeks = selisihHari(widget.awal, dipilih).clamp(0, _total - 1);
    _pager.animateToPage(
      indeks,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    if (!widget.adaData) {
      return Center(
        child: Text('Belum ada transaksi.', style: tema.textTheme.bodySmall),
      );
    }

    final hari = _hari;

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _indeks > 0 ? () => _pindah(-1) : null,
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Hari sebelumnya',
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: _pilihTanggal,
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(labelHari(hari), style: tema.textTheme.labelLarge),
              ),
            ),
            IconButton(
              onPressed: _indeks < _total - 1 ? () => _pindah(1) : null,
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Hari berikutnya',
            ),
          ],
        ),
        Expanded(
          child: PageView.builder(
            controller: _pager,
            itemCount: _total,
            onPageChanged: (indeks) => setState(() => _indeks = indeks),
            itemBuilder: (_, indeks) =>
                _DaftarHari(hari: widget.awal.add(Duration(days: indeks))),
          ),
        ),
      ],
    );
  }
}

/// Daftar transaksi satu hari beserta subtotalnya.
class _DaftarHari extends ConsumerWidget {
  const _DaftarHari({required this.hari});

  final DateTime hari;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transaksi = ref.watch(transaksiHariProvider(hari));
    final ringkasan = ref.watch(ringkasanHariProvider(hari));
    final tema = Theme.of(context);

    return transaksi.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Center(child: Text('Transaksi tidak dapat dimuat.')),
      data: (baris) {
        if (baris.isEmpty) {
          return Center(
            child: Text(
              'Tidak ada transaksi pada hari ini.',
              style: tema.textTheme.bodySmall,
            ),
          );
        }

        final total = ringkasan.value ?? (masuk: 0, keluar: 0);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            0,
            Spacing.lg,
            Spacing.xxl,
          ),
          itemCount: baris.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return _BarisKepala(
                kepala: _KepalaHari(
                  hari: hari,
                  masuk: total.masuk,
                  keluar: total.keluar,
                ),
              );
            }
            final b = baris[i - 1];
            return TransactionTile(
              baris: b,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'Ubah transaksi'),
                  builder: (_) =>
                      AddTransactionPage(transaksiId: b.transaksi.id),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Hasil pencarian lintas tanggal, dikelompokkan per hari.
class _HasilPencarian extends ConsumerWidget {
  const _HasilPencarian({required this.gulir});

  final ScrollController gulir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasil = ref.watch(_hasilProvider);
    final filter = ref.watch(_filterProvider);
    final tema = Theme.of(context);

    return hasil.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Riwayat tidak dapat dimuat.')),
      data: (baris) {
        if (baris.isEmpty) {
          return Center(
            child: Text(
              'Tidak ada hasil untuk filter ini.',
              style: tema.textTheme.bodySmall,
            ),
          );
        }

        final butir = _kelompokkan(baris);

        return Column(
          children: [
            if (filter.jumlahFilter > 0)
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
                    '${filter.jumlahFilter} filter aktif',
                    style: tema.textTheme.labelSmall,
                  ),
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: gulir,
                padding: const EdgeInsets.fromLTRB(
                  Spacing.lg,
                  0,
                  Spacing.lg,
                  Spacing.xxl,
                ),
                itemCount: butir.length,
                itemBuilder: (_, i) {
                  final b = butir[i];
                  if (b is _KepalaHari) return _BarisKepala(kepala: b);

                  final transaksi = b as BarisTransaksi;
                  return TransactionTile(
                    baris: transaksi,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'Ubah transaksi'),
                        builder: (_) => AddTransactionPage(
                          transaksiId: transaksi.transaksi.id,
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

  /// Mengelompokkan hasil per tanggal sekaligus menghitung subtotal harian.
  List<Object> _kelompokkan(List<BarisTransaksi> baris) {
    final total = <String, ({int masuk, int keluar})>{};
    for (final b in baris) {
      // Baris penyesuaian tetap tampil, tetapi bukan pemasukan/pengeluaran
      // hari itu; subtotal tidak boleh ikut naik karenanya.
      if (b.transaksi.sumber == SumberTransaksi.penyesuaian) continue;
      final hari = awalHari(
        DateTime.fromMillisecondsSinceEpoch(b.transaksi.terjadiPada),
      );
      final kunci = hari.toIso8601String();
      final lama = total[kunci] ?? (masuk: 0, keluar: 0);
      total[kunci] = b.transaksi.tipe == TipeTransaksi.pemasukan
          ? (masuk: lama.masuk + b.transaksi.nominal, keluar: lama.keluar)
          : (masuk: lama.masuk, keluar: lama.keluar + b.transaksi.nominal);
    }

    final hasil = <Object>[];
    String? kunciAktif;
    for (final b in baris) {
      final hari = awalHari(
        DateTime.fromMillisecondsSinceEpoch(b.transaksi.terjadiPada),
      );
      final kunci = hari.toIso8601String();
      if (kunci != kunciAktif) {
        kunciAktif = kunci;
        final subtotal = total[kunci] ?? (masuk: 0, keluar: 0);
        hasil.add(
          _KepalaHari(
            hari: hari,
            masuk: subtotal.masuk,
            keluar: subtotal.keluar,
          ),
        );
      }
      hasil.add(b);
    }
    return hasil;
  }
}

/// Kepala kelompok satu hari beserta subtotalnya.
class _KepalaHari {
  const _KepalaHari({
    required this.hari,
    required this.masuk,
    required this.keluar,
  });

  final DateTime hari;
  final int masuk;
  final int keluar;
}

class _BarisKepala extends StatelessWidget {
  const _BarisKepala({required this.kepala});

  final _KepalaHari kepala;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gaya = tema.textTheme.labelMedium;

    return Padding(
      padding: const EdgeInsets.only(top: Spacing.lg, bottom: Spacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              labelHari(kepala.hari),
              style: tema.textTheme.labelLarge,
            ),
          ),
          if (kepala.masuk > 0)
            Text(
              '+${formatRupiah(kepala.masuk)}',
              style: gaya?.copyWith(color: tema.colorScheme.primary),
            ),
          if (kepala.masuk > 0 && kepala.keluar > 0)
            const SizedBox(width: Spacing.sm),
          if (kepala.keluar > 0)
            Text(
              '−${formatRupiah(kepala.keluar)}',
              style: gaya?.copyWith(color: tema.colorScheme.error),
            ),
        ],
      ),
    );
  }
}
