import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../transactions/presentation/history_page.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../../transfers/presentation/transfer_form_page.dart';
import '../../wallets/presentation/wallet_form_page.dart';

/// Beranda: saldo, dompet, target, dan transaksi hari terpilih.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  DateTime _hari = DateTime.now();
  bool _sembunyikan = false;

  void _geserHari(int delta) {
    final baru = _hari.add(Duration(days: delta));
    if (baru.isAfter(DateTime.now())) return;
    setState(() => _hari = baru);
  }

  Future<void> _buka(Widget halaman) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => halaman),
  );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final saldo = ref.watch(saldoDompetProvider);
    final ringkasan = ref.watch(ringkasanHariProvider(_hari));

    final total = saldo.maybeWhen(
      data: (baris) => baris.fold<int>(0, (a, b) => a + b.saldo),
      orElse: () => 0,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.md,
            Spacing.lg,
            120,
          ),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Acisku', style: tema.textTheme.headlineSmall),
                      const SizedBox(height: 2),
                      Text(
                        formatTanggalLengkap(DateTime.now()),
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Riwayat',
                  onPressed: () => _buka(const HistoryPage()),
                  icon: const Icon(Icons.receipt_long_outlined),
                ),
                IconButton(
                  tooltip: 'Dompet',
                  onPressed: () => _buka(const WalletFormPage()),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            _KartuSaldo(
              total: total,
              masuk: ringkasan.value?.masuk ?? 0,
              keluar: ringkasan.value?.keluar ?? 0,
              tersembunyi: _sembunyikan,
              onToggle: () => setState(() => _sembunyikan = !_sembunyikan),
            ),
            const SizedBox(height: Spacing.lg),
            SizedBox(
              height: 84,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: Spacing.lg),
                children: [
                  PilAksi(
                    ikon: Icons.swap_horiz,
                    label: 'Transfer',
                    onTap: () => _buka(const TransferFormPage()),
                  ),
                  const SizedBox(width: Spacing.sm),
                  PilAksi(
                    ikon: Icons.category_outlined,
                    label: 'Kategori',
                    onTap: () => _buka(const CategoryPage()),
                  ),
                  const SizedBox(width: Spacing.sm),
                  PilAksi(
                    ikon: Icons.savings_outlined,
                    label: 'Target',
                    onTap: () => _buka(const GoalFormPage()),
                  ),
                  const SizedBox(width: Spacing.sm),
                  PilAksi(
                    ikon: Icons.history,
                    label: 'Riwayat',
                    onTap: () => _buka(const HistoryPage()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.xl),
            KepalaSeksi(
              judul: 'Dompet Saya',
              aksi: 'Kelola',
              onAksi: () => _buka(const WalletFormPage()),
            ),
            _DaftarDompet(
              tersembunyi: _sembunyikan,
              onKelola: () => _buka(const WalletFormPage()),
            ),
            const SizedBox(height: Spacing.xl),
            KepalaSeksi(
              judul: 'Target Tabungan',
              aksi: 'Kelola',
              onAksi: () => _buka(const GoalFormPage()),
            ),
            _DaftarTarget(
              onKelola: () => _buka(const GoalFormPage()),
            ),
            const SizedBox(height: Spacing.xl),
            KepalaSeksi(
              judul: _hari.isSameDayAs(DateTime.now())
                  ? 'Transaksi Hari Ini'
                  : labelHari(_hari),
              aksi: 'Lihat semua',
              onAksi: () => _buka(const HistoryPage()),
            ),
            Row(
              children: [
                IconButton(
                  onPressed: () => _geserHari(-1),
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Hari sebelumnya',
                  visualDensity: VisualDensity.compact,
                ),
                Text(
                  formatTanggalPendek(_hari),
                  style: tema.textTheme.labelMedium,
                ),
                IconButton(
                  onPressed: _hari.isBefore(DateTime.now())
                      ? () => _geserHari(1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Hari berikutnya',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: Spacing.xs),
            _DaftarTransaksi(
              hari: _hari,
              tersembunyi: _sembunyikan,
              onKeRiwayat: () => _buka(const HistoryPage()),
            ),
          ],
        ),
      ),
    );
  }
}

extension on DateTime {
  bool isSameDayAs(DateTime lain) =>
      year == lain.year && month == lain.month && day == lain.day;
}

/// Kartu saldo: nominal besar, pemasukan dan pengeluaran hari ini.
class _KartuSaldo extends StatelessWidget {
  const _KartuSaldo({
    required this.total,
    required this.masuk,
    required this.keluar,
    required this.tersembunyi,
    required this.onToggle,
  });

  final int total;
  final int masuk;
  final int keluar;
  final bool tersembunyi;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gelap = tema.brightness == Brightness.dark;
    final latar = gelap
        ? tema.colorScheme.surfaceContainerHigh
        : tema.colorScheme.primary;
    final atas = gelap
        ? tema.colorScheme.onSurface
        : tema.colorScheme.onPrimary;
    final redup = atas.withValues(alpha: 0.72);

    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: gelap ? Border.all(color: tema.colorScheme.outline) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'TOTAL SALDO',
                style: tema.textTheme.labelSmall?.copyWith(
                  color: redup,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onToggle,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  tersembunyi ? Icons.visibility_off : Icons.visibility,
                  color: redup,
                  size: 20,
                ),
                tooltip: tersembunyi ? 'Tampilkan saldo' : 'Sembunyikan saldo',
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              tersembunyi ? 'Rp••••••' : formatRupiah(total),
              style: tema.textTheme.displayLarge?.copyWith(color: atas),
            ),
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            'Seluruh dompet',
            style: tema.textTheme.bodySmall?.copyWith(color: redup),
          ),
          const SizedBox(height: Spacing.md),
          Divider(color: atas.withValues(alpha: 0.18), height: 1),
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              Expanded(
                child: _KolomSaldo(
                  label: 'Pemasukan',
                  nilai: masuk,
                  positif: true,
                  warnaAtas: atas,
                  redup: redup,
                  tersembunyi: tersembunyi,
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: atas.withValues(alpha: 0.18),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: _KolomSaldo(
                  label: 'Pengeluaran',
                  nilai: keluar,
                  positif: false,
                  warnaAtas: atas,
                  redup: redup,
                  tersembunyi: tersembunyi,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KolomSaldo extends StatelessWidget {
  const _KolomSaldo({
    required this.label,
    required this.nilai,
    required this.positif,
    required this.warnaAtas,
    required this.redup,
    required this.tersembunyi,
  });

  final String label;
  final int nilai;
  final bool positif;
  final Color warnaAtas;
  final Color redup;
  final bool tersembunyi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: positif
                    ? tema.colorScheme.secondary
                    : tema.colorScheme.error,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: Spacing.xs),
            Text(
              label,
              style: tema.textTheme.labelMedium?.copyWith(color: redup),
            ),
          ],
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            tersembunyi
                ? 'Rp•••'
                : formatRupiahBertanda(nilai, pemasukan: positif),
            style: tema.textTheme.titleMedium?.copyWith(color: warnaAtas),
          ),
        ),
      ],
    );
  }
}

class _DaftarDompet extends ConsumerWidget {
  const _DaftarDompet({required this.tersembunyi, required this.onKelola});

  final bool tersembunyi;
  final VoidCallback onKelola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dompet = ref.watch(dompetAktifProvider);
    final saldo = ref.watch(saldoDompetProvider);
    final tema = Theme.of(context);

    return dompet.when(
      loading: () => const SizedBox(
        height: 96,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (baris) {
        if (baris.isEmpty) {
          return KosongSeksi(
            ikon: Icons.account_balance_wallet_outlined,
            judul: 'Belum ada dompet',
            keterangan: 'Buat dompet pertama untuk mulai mencatat.',
            aksi: 'Buat dompet',
            onAksi: onKelola,
          );
        }

        final peta = {
          for (final s in saldo.value ?? const []) s.walletId: s.saldo,
        };

        return SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: baris.length,
            separatorBuilder: (_, _) => const SizedBox(width: Spacing.md),
            itemBuilder: (_, i) {
              final d = baris[i];
              final warna = Color(d.warna);

              return Container(
                width: 168,
                padding: const EdgeInsets.all(Spacing.md),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(Radii.sheet),
                  border: Border.all(
                    color: warna.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: warna.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(ikonDari(d.ikon), size: 17, color: warna),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.nama,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.labelSmall?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tersembunyi
                                ? 'Rp•••'
                                : formatRupiah(peta[d.id] ?? d.saldoAwal),
                            style: tema.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _DaftarTarget extends ConsumerWidget {
  const _DaftarTarget({required this.onKelola});

  final VoidCallback onKelola;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(targetProvider);
    final progres = ref.watch(progresTargetProvider);
    final tema = Theme.of(context);

    return target.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (daftar) {
        if (daftar.isEmpty) {
          return KosongSeksi(
            ikon: Icons.savings_outlined,
            judul: 'Belum ada target tabungan',
            keterangan: 'Tentukan target agar menabung punya arah.',
            aksi: 'Buat target',
            onAksi: onKelola,
          );
        }

        final peta = progres.value ?? const [];

        return Column(
          children: [
            for (var i = 0; i < daftar.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
                child: KartuLembut(
                  padding: const EdgeInsets.all(Spacing.md),
                  onTap: onKelola,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            ikonDari(daftar[i].ikon),
                            size: 18,
                            color: tema.colorScheme.primary,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Expanded(
                            child: Text(
                              daftar[i].nama,
                              style: tema.textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            '${((peta.length > i ? peta[i].terkumpul : 0) / daftar[i].targetNominal * 100).clamp(0, 100).toStringAsFixed(2)}%',
                            style: tema.textTheme.labelMedium?.copyWith(
                              color: tema.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(Radii.kecil),
                        child: LinearProgressIndicator(
                          value: daftar[i].targetNominal == 0
                              ? 0
                              : ((peta.length > i ? peta[i].terkumpul : 0) /
                                        daftar[i].targetNominal)
                                    .clamp(0.0, 1.0),
                          minHeight: 6,
                        ),
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        '${formatRupiah(peta.length > i ? peta[i].terkumpul : 0)} dari ${formatRupiah(daftar[i].targetNominal)}',
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DaftarTransaksi extends ConsumerWidget {
  const _DaftarTransaksi({
    required this.hari,
    required this.tersembunyi,
    required this.onKeRiwayat,
  });

  final DateTime hari;
  final bool tersembunyi;
  final VoidCallback onKeRiwayat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transaksi = ref.watch(transaksiHariProvider(hari));

    return transaksi.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(Spacing.lg),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const Text('Transaksi tidak dapat dimuat.'),
      data: (baris) {
        if (baris.isEmpty) {
          return KosongSeksi(
            ikon: Icons.receipt_long_outlined,
            judul: 'Belum ada transaksi',
            keterangan: 'Transaksi pada hari ini akan muncul di sini.',
            aksi: 'Lihat riwayat',
            onAksi: onKeRiwayat,
          );
        }

        if (tersembunyi) {
          return KartuLembut(
            child: Text(
              'Nominal disembunyikan.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        }

        return Column(
          children: [for (final b in baris) TransactionTile(baris: b)],
        );
      },
    );
  }
}
