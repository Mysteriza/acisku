import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../transactions/presentation/history_page.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../../wallets/presentation/wallet_form_page.dart';

/// Beranda: ringkasan saldo, dompet, target tabungan, dan transaksi harian.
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final saldo = ref.watch(saldoDompetProvider);
    final ringkasan = ref.watch(ringkasanHariProvider(_hari));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.lg,
            Spacing.lg,
            120,
          ),
          children: [
            Text('Acisku', style: tema.textTheme.headlineSmall),
            const SizedBox(height: Spacing.xs),
            Text(
              formatTanggalLengkap(DateTime.now()),
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.lg),

            // Kartu saldo
            Builder(
              builder: (_) {
                final total = saldo.maybeWhen(
                  data: (baris) => baris.fold<int>(0, (a, b) => a + b.saldo),
                  orElse: () => 0,
                );
                return _KartuSaldo(
                  total: total,
                  tersembunyi: _sembunyikan,
                  onToggle: () => setState(() => _sembunyikan = !_sembunyikan),
                );
              },
            ),
            const SizedBox(height: Spacing.md),

            // Ringkasan hari
            Row(
              children: [
                Expanded(
                  child: _KartuRingkasan(
                    label: 'Pemasukan',
                    nilai: ringkasan.value?.masuk ?? 0,
                    positif: true,
                  ),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: _KartuRingkasan(
                    label: 'Pengeluaran',
                    nilai: ringkasan.value?.keluar ?? 0,
                    positif: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.xl),

            _JudulSeksi(
              judul: 'Dompet',
              aksi: 'Kelola',
              onAksi: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const WalletFormPage()),
              ),
            ),
            const SizedBox(height: Spacing.md),
            _DaftarDompet(),

            const SizedBox(height: Spacing.xl),
            _JudulSeksi(
              judul: 'Target Tabungan',
              aksi: 'Tambah',
              onAksi: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const GoalFormPage()),
              ),
            ),
            const SizedBox(height: Spacing.md),
            _DaftarTarget(),

            const SizedBox(height: Spacing.xl),

            // Transaksi hari ini dengan geser kiri/kanan
            GestureDetector(
              onHorizontalDragEnd: (detail) {
                final v = detail.primaryVelocity ?? 0;
                if (v > 200) _geserHari(-1);
                if (v < -200) _geserHari(1);
              },
              child: _JudulSeksi(
                judul: labelHari(_hari),
                aksi: 'Riwayat',
                onAksi: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const HistoryPage()),
                ),
              ),
            ),
            const SizedBox(height: Spacing.xs),
            Row(
              children: [
                IconButton(
                  onPressed: () => _geserHari(-1),
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Hari sebelumnya',
                ),
                IconButton(
                  onPressed: _hari.isBefore(DateTime.now())
                      ? () => _geserHari(1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Hari berikutnya',
                ),
                const Spacer(),
                Text(
                  formatTanggalPendek(_hari),
                  style: tema.textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            _DaftarTransaksi(hari: _hari),
          ],
        ),
      ),
    );
  }
}

class _KartuSaldo extends StatelessWidget {
  const _KartuSaldo({
    required this.total,
    required this.tersembunyi,
    required this.onToggle,
  });

  final int total;
  final bool tersembunyi;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Di tema gelap kartu hijau terang terbaca sebagai blok neon, jadi
    // permukaan gelap netral dipakai dan hijau hanya menjadi aksen.
    final gelap = tema.brightness == Brightness.dark;
    final latar = gelap
        ? tema.colorScheme.surfaceContainerHigh
        : tema.colorScheme.primary;
    final atas = gelap
        ? tema.colorScheme.onSurface
        : tema.colorScheme.onPrimary;

    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(Radii.kartu),
        border: gelap ? Border.all(color: tema.colorScheme.outline) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Total Saldo',
                style: tema.textTheme.labelMedium?.copyWith(color: atas),
              ),
              const Spacer(),
              IconButton(
                onPressed: onToggle,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  tersembunyi ? Icons.visibility_off : Icons.visibility,
                  color: atas,
                  size: 20,
                ),
                tooltip: tersembunyi ? 'Tampilkan saldo' : 'Sembunyikan saldo',
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              tersembunyi ? 'Rp••••••' : formatRupiah(total),
              style: tema.textTheme.displayLarge?.copyWith(color: atas),
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuRingkasan extends StatelessWidget {
  const _KartuRingkasan({
    required this.label,
    required this.nilai,
    required this.positif,
  });

  final String label;
  final int nilai;
  final bool positif;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = positif ? tema.colorScheme.secondary : tema.colorScheme.error;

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
              formatRupiahBertanda(nilai, pemasukan: positif),
              style: tema.textTheme.titleLarge?.copyWith(color: warna),
            ),
          ),
        ],
      ),
    );
  }
}

class _JudulSeksi extends StatelessWidget {
  const _JudulSeksi({
    required this.judul,
    required this.aksi,
    required this.onAksi,
  });

  final String judul;
  final String aksi;
  final VoidCallback onAksi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      children: [
        Text(judul, style: tema.textTheme.titleMedium),
        const Spacer(),
        TextButton(onPressed: onAksi, child: Text(aksi)),
      ],
    );
  }
}

class _DaftarDompet extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dompet = ref.watch(dompetAktifProvider);
    final saldo = ref.watch(saldoDompetProvider);
    final tema = Theme.of(context);

    return dompet.when(
      loading: () => const SizedBox(
        height: 72,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (baris) {
        if (baris.isEmpty) {
          return _Kosong(
            ikon: Icons.account_balance_wallet_outlined,
            pesan:
                'Belum ada dompet. Buat dompet pertama Anda untuk mulai '
                'mencatat.',
            aksi: 'Buat dompet',
            onAksi: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WalletFormPage()),
            ),
          );
        }

        final peta = {
          for (final s in saldo.value ?? const []) s.walletId: s.saldo,
        };

        return SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: baris.length,
            separatorBuilder: (_, _) => const SizedBox(width: Spacing.md),
            itemBuilder: (_, i) {
              final d = baris[i];
              return Container(
                width: 152,
                padding: const EdgeInsets.all(Spacing.md),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(Radii.kontrol),
                  border: Border.all(color: tema.colorScheme.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(ikonDari(d.ikon), size: 16, color: Color(d.warna)),
                        const SizedBox(width: Spacing.xs),
                        Expanded(
                          child: Text(
                            d.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.labelMedium,
                          ),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatRupiah(peta[d.id] ?? d.saldoAwal),
                        style: tema.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
          return _Kosong(
            ikon: Icons.savings_outlined,
            pesan: 'Belum ada target tabungan.',
            aksi: 'Buat target',
            onAksi: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GoalFormPage()),
            ),
          );
        }

        final peta = progres.value ?? const [];

        return Column(
          children: [
            for (var i = 0; i < daftar.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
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
                      Row(
                        children: [
                          Icon(ikonDari(daftar[i].ikon), size: 16),
                          const SizedBox(width: Spacing.xs),
                          Expanded(
                            child: Text(
                              daftar[i].nama,
                              style: tema.textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            '${((peta.length > i ? peta[i].terkumpul : 0) / daftar[i].targetNominal * 100).clamp(0, 100).toStringAsFixed(2)}%',
                            style: tema.textTheme.labelMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.xs),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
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
  const _DaftarTransaksi({required this.hari});

  final DateTime hari;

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
          return _Kosong(
            ikon: Icons.receipt_long_outlined,
            pesan: 'Belum ada transaksi pada hari ini.',
            aksi: 'Catat sekarang',
            onAksi: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryPage()),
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

class _Kosong extends StatelessWidget {
  const _Kosong({
    required this.ikon,
    required this.pesan,
    required this.aksi,
    required this.onAksi,
  });

  final IconData ikon;
  final String pesan;
  final String aksi;
  final VoidCallback onAksi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.kontrol),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        children: [
          Icon(ikon, size: 28, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: Spacing.sm),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.xs),
          TextButton(onPressed: onAksi, child: Text(aksi)),
        ],
      ),
    );
  }
}
