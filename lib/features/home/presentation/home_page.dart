import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/label_tipe_dompet.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/presentation/dana_target.dart';
import '../../goals/presentation/goal_form_page.dart';
import '../../settings/presentation/backup_aksi.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../../transactions/presentation/history_page.dart';
import '../../transactions/presentation/transaction_tile.dart';
import '../../wallets/presentation/dompet_sheet.dart';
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

  @override
  void initState() {
    super.initState();
    unawaited(_muatSembunyi());
  }

  /// Pilihan sembunyikan nominal bertahan antar-sesi. Tanpa ini, setiap
  /// aplikasi dibuka saldo kembali terlihat walau sebelumnya disembunyikan.
  Future<void> _muatSembunyi() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final sembunyi = await repo.saldoTersembunyi();
    if (!mounted) return;
    setState(() => _sembunyikan = sembunyi);
  }

  Future<void> _toggleSembunyi() async {
    final baru = !_sembunyikan;
    setState(() => _sembunyikan = baru);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setSaldoTersembunyi(baru);
  }

  void _geserHari(int delta) {
    final baru = _hari.add(Duration(days: delta));
    if (baru.isAfter(DateTime.now())) return;
    setState(() => _hari = baru);
  }

  Future<void> _buka(Widget halaman, String nama) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: nama),
      builder: (_) => halaman,
    ),
  );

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
        // Angka masuk/keluar hari ini ditampilkan sebagai lencana: pengguna
        // membacanya secepat nominal utama, jadi tidak boleh jadi teks kecil.
        sorotRincian: true,
      ),
      for (final d in dompet)
        IsiKartu(
          id: d.id,
          judul: d.nama,
          nominal: peta[d.id] ?? d.saldoAwal,
          warna: Color(d.warna),
          ikon: d.ikon,
          // Kartu dompet adalah pintasan ubah dompet: nama, saldo, ikon, warna.
          onTap: () => tampilkanFormDompet(
            context,
            awal: d,
            saldoSaatIni: peta[d.id] ?? d.saldoAwal,
          ),
          // Jenis dompet mengisi baris keterangan di bawah nominal; kartu
          // dompet tidak punya lencana seperti kartu Total Saldo.
          keterangan: labelTipe(d.tipe),
        ),
    ];
  }

  /// Kepala Beranda: judul, tanggal, jam, dan status offline.
  Widget _kepala(ThemeData tema) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.sm, Spacing.lg, 0),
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
    );
  }

  /// Tumpukan kartu saldo.
  Widget _kartu(BuildContext context, double tinggiKartu) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.lg, Spacing.lg, 0),
      child: TumpukanSaldo(
        kartu: _susunKartu(context),
        tinggiKartu: tinggiKartu,
        tersembunyi: _sembunyikan,
        onToggleSembunyi: _toggleSembunyi,
      ),
    );
  }

  /// Daftar target dan transaksi. Bisa digulir sendiri, dan tarik ke bawah
  /// berarti minta cadangan manual ke cloud.
  Widget _daftar() {
    final tema = Theme.of(context);
    final adaDompet =
        (ref.watch(dompetAktifProvider).value ?? const <Dompet>[]).isNotEmpty;

    return RefreshIndicator(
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
          // Ruang ekstra agar kartu terakhir bisa digulir melewati tombol
          // tengah, bukan berhenti di bawahnya.
          Spacing.xxl + 64,
        ),
        children: [
          // Tanpa dompet, tidak ada yang bisa dicatat. Beranda menyebutkan itu
          // di sini beserta jalan keluarnya, bukan menampilkan Rp0 tanpa
          // penjelasan.
          if (!adaDompet) ...[
            KosongSeksi(
              ikon: Icons.account_balance_wallet_outlined,
              judul: 'Belum ada dompet',
              keterangan: 'Dompet dipakai untuk mencatat ke mana uang masuk dan keluar.',
              aksi: 'Buat dompet',
              onAksi: () => tampilkanFormDompet(context),
            ),
            const SizedBox(height: Spacing.lg),
          ],
          // Aktivitas hari ini lebih dulu: itu yang dibuka berulang kali.
          // Target tabungan tetap di bawahnya, bukan menghalangi daftar.
          KepalaSeksi(
            judul: _hari.isSameDayAs(DateTime.now())
                ? 'Transaksi Hari Ini'
                : labelHari(_hari),
            aksi: 'Lihat semua',
            onAksi: () => _buka(const HistoryPage(), 'Riwayat'),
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
          const SizedBox(height: Spacing.xl),
          KepalaSeksi(
            judul: 'Target Tabungan',
            aksi: 'Kelola',
            onAksi: () => _buka(const GoalFormPage(), 'Target tabungan'),
          ),
          const _DaftarTarget(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, batas) {
            // Beranda mendatar (HP diputar) hanya punya ~360 dp tinggi. Kartu
            // dan daftar ditumpuk vertikal membuat daftar tidak kebagian ruang
            // sama sekali, jadi di mode ini keduanya diletakkan berdampingan.
            final mendatar =
                batas.maxWidth > batas.maxHeight && batas.maxHeight < 560;

            // Tinggi kartu dipatok karena isinya berupa teks yang ikut
            // membesar mengikuti skala huruf perangkat. Tanpa penyesuaian ini,
            // isi kartu meluber pada skala 1,5× dan 2× (10 dan 48 dp).
            // Batas atasnya 1,35 supaya kartu tidak memakan seluruh layar.
            final faktorTeks = MediaQuery.textScalerOf(context)
                .scale(1.0)
                .clamp(1.0, 1.35);

            if (mendatar) {
              final lebarKiri = (batas.maxWidth * 0.46).clamp(280.0, 460.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: lebarKiri,
                    child: Column(
                      children: [
                        _kepala(tema),
                        _kartu(context, 132 * faktorTeks),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: _daftar()),
                ],
              );
            }

            // Di layar pendek kartu ikut mengecil supaya daftar tetap dapat
            // ruang untuk digulir.
            final tinggiKartu =
                (batas.maxHeight * 0.30).clamp(128.0, 178.0) * faktorTeks;
            return Column(
              children: [
                _kepala(tema),
                _kartu(context, tinggiKartu),
                Expanded(child: _daftar()),
              ],
            );
          },
        ),
      ),
    );
  }
}

extension on DateTime {
  bool isSameDayAs(DateTime lain) =>
      year == lain.year && month == lain.month && day == lain.day;
}

/// Target tabungan di Beranda: deret kartu ringkas yang digeser ke samping.
///
/// Tiga kartu bertumpuk vertikal menghabiskan tinggi layar dan mendorong
/// transaksi hari ini ke bawah. Deret mendatar memuat semua target tanpa
/// memanjangkan Beranda, dan hanya memakan satu baris tinggi.
class _DaftarTarget extends ConsumerWidget {
  const _DaftarTarget();

  /// Lebar satu kartu mengikuti layar supaya kartu berikutnya tetap mengintip,
  /// sehingga jelas deretnya bisa digeser.
  double _lebarKartu(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * 0.72).clamp(230.0, 320.0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(targetProvider);
    final progres = ref.watch(progresTargetProvider);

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

        final peta = {
          for (final p in progres.value ?? const <ProgresTarget>[])
            p.goalId: p.terkumpul,
        };
        final lebar = _lebarKartu(context);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < daftar.length; i++) ...[
                if (i > 0) const SizedBox(width: Spacing.sm),
                SizedBox(
                  width: lebar,
                  child: _KartuTarget(
                    target: daftar[i],
                    terkumpul: peta[daftar[i].id] ?? 0,
                    onTap: () => tampilkanDanaTarget(
                      context,
                      daftar[i],
                      terkumpul: peta[daftar[i].id] ?? 0,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Satu kartu target pada deret Beranda.
class _KartuTarget extends StatelessWidget {
  const _KartuTarget({
    required this.target,
    required this.terkumpul,
    required this.onTap,
  });

  final TargetTabungan target;
  final int terkumpul;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final persen = target.targetNominal <= 0
        ? 0.0
        : (terkumpul / target.targetNominal).clamp(0.0, 1.0);
    final adaDana = terkumpul > 0;

    return KartuLembut(
      padding: const EdgeInsets.all(Spacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(Radii.kecil),
                ),
                child: Icon(
                  ikonDari(target.ikon),
                  size: 18,
                  color: tema.colorScheme.primary,
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      target.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      adaDana
                          ? '${(persen * 100).round()}% terkumpul'
                          : 'Belum ada dana',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: adaDana
                            ? tema.colorScheme.primary
                            : tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.xs),
              Icon(
                Icons.add_circle_outline,
                size: 18,
                color: tema.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.kecil),
            child: LinearProgressIndicator(value: persen, minHeight: 6),
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            '${formatRupiah(terkumpul)} dari '
            '${formatRupiah(target.targetNominal)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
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
        // Baris penyesuaian saldo bukan arus kas. Ia tetap ada di Riwayat,
        // tetapi Beranda menampilkan uang masuk/keluar hari itu saja supaya
        // daftar dan lencana Masuk/Keluar di kartu saldo tidak bertentangan.
        final kas = [
          for (final b in baris)
            if (b.transaksi.sumber != SumberTransaksi.penyesuaian) b,
        ];
        if (kas.isEmpty) {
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
          children: [
            for (final b in kas)
              TransactionTile(
                baris: b,
                // Baris di Beranda juga membuka form ubah, sama seperti di
                // Riwayat. Tanpa ini barisnya tampak bisa ditekan tetapi diam.
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        AddTransactionPage(transaksiId: b.transaksi.id),
                    fullscreenDialog: true,
                  ),
                ),
              ),
          ],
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
    // Menit saja: detik yang berdetak tiap detik memicu repaint terus-menerus
    // tanpa menambah informasi yang berguna di kepala Beranda.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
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
      '${dua(_sekarang.hour)}:${dua(_sekarang.minute)}',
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
            message: 'Offline, cadangan otomatis dijeda sampai online',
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
