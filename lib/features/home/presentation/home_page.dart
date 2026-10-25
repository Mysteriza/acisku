import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/ikon.dart';
import '../../../core/format/label_tipe_dompet.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../settings/presentation/backup_aksi.dart';
import '../../transactions/presentation/history_page.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../../transfers/presentation/transfer_form_page.dart';
import 'tumpukan_saldo.dart';

/// Beranda: tumpukan kartu saldo, target tabungan, dan transaksi hari terpilih.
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

  Future<void> _buka(Widget halaman) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => halaman));

  /// Kartu pertama selalu total saldo, diikuti tiap dompet sesuai urutan.
  ///
  /// Dompet tidak lagi punya daftar terpisah di bawah: semuanya hidup di dalam
  /// tumpukan kartu yang sama.
  List<IsiKartu> _susunKartu(BuildContext context) {
    final tema = Theme.of(context);
    final dompet = ref.watch(dompetAktifProvider).value ?? const [];
    final saldo = ref.watch(saldoDompetProvider).value ?? const [];
    final ringkasan = ref.watch(ringkasanHariProvider(_hari)).value;

    final peta = {for (final s in saldo) s.walletId: s.saldo};
    final total = saldo.fold<int>(0, (a, b) => a + b.saldo);

    return [
      IsiKartu(
        judul: 'Total Saldo',
        nominal: total,
        warna: tema.colorScheme.primary,
        ikon: 'wallet',
        keterangan: 'Seluruh dompet',
        rincianKiri: 'Masuk ${formatRupiah(ringkasan?.masuk ?? 0)}',
        rincianKanan: 'Keluar ${formatRupiah(ringkasan?.keluar ?? 0)}',
      ),
      for (final d in dompet)
        IsiKartu(
          judul: d.nama,
          nominal: peta[d.id] ?? d.saldoAwal,
          warna: Color(d.warna),
          ikon: d.ikon,
          // Jenis dompet hanya ditulis bila berbeda dari namanya, supaya kaki
          // kartu tidak mengulang teks yang sama.
          rincianKiri: labelTipe(d.tipe) == d.nama ? null : labelTipe(d.tipe),
          bisaTransfer: true,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        // Judul dan tumpukan kartu diam di tempat; hanya daftar di bawahnya
        // yang bisa digulir. Dengan begitu geseran vertikal pada kartu tidak
        // berebut gestur dengan daftar.
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.sm,
                Spacing.lg,
                0,
              ),
              // Judul di kiri, tanggal menempel rata kanan pada baris yang sama.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('Acisku', style: tema.textTheme.headlineSmall),
                  const SizedBox(width: Spacing.md),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                          child: Text(
                            '${formatTanggalPendek(DateTime.now())} '
                            '${DateTime.now().year}',
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: Spacing.sm),
                        // Detik ikut ditampilkan supaya jam terlihat hidup.
                        const _JamBerjalan(),
                        const _LencanaOffline(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.lg,
                Spacing.lg,
                0,
              ),
              child: TumpukanSaldo(
                kartu: _susunKartu(context),
                tersembunyi: _sembunyikan,
                onToggleSembunyi: () =>
                    setState(() => _sembunyikan = !_sembunyikan),
                onTransfer: () => _buka(const TransferFormPage()),
              ),
            ),
            Expanded(
              // Menarik daftar ke bawah meminta cadangan manual ke cloud.
              // Indikator berputar sampai permintaan dan konfirmasinya selesai.
              child: RefreshIndicator(
                onRefresh: () async {
                  await backupManualKeCloud(context, ref);
                },
                child: ListView(
                  // Daftar yang isinya pendek tetap bisa ditarik.
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.xl,
                    Spacing.lg,
                    // Ruang ekstra agar kartu terakhir bisa digulir melewati
                    // tombol tengah, bukan berhenti di bawahnya.
                    Spacing.xxl + 64,
                  ),
                  children: [
                    KepalaSeksi(
                      judul: 'Target Tabungan',
                      aksi: 'Kelola',
                      onAksi: () => _buka(const GoalFormPage()),
                    ),
                    _DaftarTarget(),
                    const SizedBox(height: Spacing.lg),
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
                        Expanded(
                          child: Text(
                            formatTanggalPendek(_hari),
                            textAlign: TextAlign.center,
                            style: tema.textTheme.labelMedium,
                          ),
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
                    _DaftarTransaksi(hari: _hari, tersembunyi: _sembunyikan),
                  ],
                ),
              ),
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

class _DaftarTarget extends ConsumerStatefulWidget {
  const _DaftarTarget();

  @override
  ConsumerState<_DaftarTarget> createState() => _DaftarTargetState();
}

class _DaftarTargetState extends ConsumerState<_DaftarTarget> {
  /// Beranda hanya menampilkan tiga kartu pertama; sisanya dibuka manual agar
  /// halaman tidak memanjang tanpa batas.
  static const int _batasTampil = 3;

  bool _terbuka = false;

  @override
  Widget build(BuildContext context) {
    final target = ref.watch(targetProvider);
    final progres = ref.watch(progresTargetProvider);
    final tema = Theme.of(context);

    return target.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (daftar) {
        if (daftar.isEmpty) {
          return const KosongSeksi(
            ikon: Icons.savings_outlined,
            judul: 'Belum ada target tabungan',
          );
        }

        final peta = progres.value ?? const [];
        final tampil = _terbuka
            ? daftar.length
            : daftar.length.clamp(0, _batasTampil);

        return Column(
          children: [
            for (var i = 0; i < tampil; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
                child: KartuLembut(
                  padding: const EdgeInsets.all(Spacing.md),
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
            if (daftar.length > _batasTampil)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _terbuka = !_terbuka),
                  icon: Icon(
                    _terbuka ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                  label: Text(
                    _terbuka
                        ? 'Ringkas target'
                        : 'Lihat ${daftar.length - _batasTampil} target lain',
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
  const _DaftarTransaksi({required this.hari, required this.tersembunyi});

  final DateTime hari;
  final bool tersembunyi;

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
          return const KosongSeksi(
            ikon: Icons.receipt_long_outlined,
            judul: 'Belum ada transaksi',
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

/// Jam berjalan (jam:menit:detik) di sebelah tanggal.
///
/// Dipisah menjadi widget sendiri supaya hanya bagian ini yang dibangun ulang
/// setiap detik, bukan seluruh Beranda.
class _JamBerjalan extends StatefulWidget {
  const _JamBerjalan();

  @override
  State<_JamBerjalan> createState() => _JamBerjalanState();
}

class _JamBerjalanState extends State<_JamBerjalan> {
  late Timer _timer;
  DateTime _sekarang = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _sekarang = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String dua(int nilai) => nilai.toString().padLeft(2, '0');

    return Text(
      '${dua(_sekarang.hour)}:${dua(_sekarang.minute)}:'
      '${dua(_sekarang.second)}',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }
}

/// Penanda kecil saat perangkat tidak terhubung internet.
///
/// Aplikasi tetap berfungsi penuh secara lokal; lencana ini menjelaskan kenapa
/// cadangan otomatis sedang dijeda. Hilang sendiri begitu koneksi kembali.
class _LencanaOffline extends ConsumerWidget {
  const _LencanaOffline();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final koneksi = ref.watch(koneksiProvider);
    final tema = Theme.of(context);

    return ValueListenableBuilder<bool>(
      valueListenable: koneksi.online,
      builder: (_, online, _) {
        if (online) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(left: Spacing.xs),
          child: Tooltip(
            message: 'Offline — cadangan otomatis dijeda sampai online',
            child: Icon(
              Icons.cloud_off_outlined,
              size: 15,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }
}
