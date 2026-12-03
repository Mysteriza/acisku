import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Arah perpindahan dana pada sebuah target tabungan.
enum ArahDana {
  /// Uang masuk ke target; bila dompet dipilih, saldo dompet berkurang.
  masuk,

  /// Uang keluar dari target dan kembali ke dompet.
  keluar,

  /// Menyetel total tabungan langsung ke angka tertentu.
  setel,
}

/// Membuka lembar dana untuk [goal].
///
/// Mengembalikan `true` bila ada perubahan yang tersimpan.
Future<bool> tampilkanDanaTarget(
  BuildContext context,
  TargetTabungan goal, {
  ArahDana arah = ArahDana.masuk,
  int terkumpul = 0,
}) async {
  final hasil = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SheetDana(goal: goal, arah: arah, terkumpul: terkumpul),
  );
  return hasil == true;
}

/// Membuka riwayat setoran sebuah target.
Future<void> tampilkanRiwayatTarget(BuildContext context, TargetTabungan goal) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SheetRiwayat(goal: goal),
  );
}

/// Lembar tambah dana, tarik dana, atau setel saldo target.
///
/// Dompet sumber/tujuan bersifat opsional: dana boleh dicatat tanpa menyentuh
/// saldo dompet mana pun.
class _SheetDana extends ConsumerStatefulWidget {
  const _SheetDana({
    required this.goal,
    this.arah = ArahDana.masuk,
    this.terkumpul = 0,
  });

  final TargetTabungan goal;
  final ArahDana arah;
  final int terkumpul;

  @override
  ConsumerState<_SheetDana> createState() => _SheetDanaState();
}

class _SheetDanaState extends ConsumerState<_SheetDana> {
  final _nominal = TextEditingController();

  /// `null` berarti tidak memakai dompet.
  String? _walletId;
  bool _sibuk = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    if (widget.arah == ArahDana.setel && widget.terkumpul > 0) {
      _nominal.text = formatRupiah(widget.terkumpul, denganSimbol: false);
    }
  }

  @override
  void dispose() {
    _nominal.dispose();
    super.dispose();
  }

  bool get _pakaiDompet => widget.arah != ArahDana.setel;

  String get _judul => switch (widget.arah) {
    ArahDana.masuk => 'Tambah dana',
    ArahDana.keluar => 'Tarik dana',
    ArahDana.setel => 'Setel saldo target',
  };

  String get _labelNominal => switch (widget.arah) {
    ArahDana.masuk => 'Nominal',
    ArahDana.keluar => 'Nominal ditarik',
    ArahDana.setel => 'Saldo target sekarang',
  };

  Future<void> _simpan() async {
    final nominal = parseRupiah(_nominal.text) ?? 0;

    if (widget.arah == ArahDana.setel) {
      if (nominal == widget.terkumpul || _sibuk) return;
    } else if (nominal <= 0 || _sibuk) {
      return;
    }

    if (widget.arah == ArahDana.keluar && nominal > widget.terkumpul) {
      setState(() {
        _galat =
            'Dana terkumpul hanya ${formatRupiah(widget.terkumpul)}. '
            'Tidak bisa menarik lebih dari itu.';
      });
      return;
    }

    setState(() {
      _sibuk = true;
      _galat = null;
    });

    final repo = await ref.read(goalRepositoryProvider.future);
    switch (widget.arah) {
      case ArahDana.masuk:
        await repo.tambahDana(
          goalId: widget.goal.id,
          walletId: _walletId,
          nominal: nominal,
        );
      case ArahDana.keluar:
        await repo.tarikDana(
          goalId: widget.goal.id,
          walletId: _walletId,
          nominal: nominal,
        );
      case ArahDana.setel:
        await repo.sesuaikanSaldo(goalId: widget.goal.id, saldoBaru: nominal);
    }
    await sinkronkanWidget(ref);

    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final dompet = ref.watch(dompetAktifProvider);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$_judul: ${widget.goal.nama}',
              style: tema.textTheme.titleMedium,
            ),
            if (_pakaiDompet)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: Text(
                  'Terkumpul saat ini ${formatRupiah(widget.terkumpul)}.',
                  style: tema.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nominal,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: InputDecoration(
                labelText: _labelNominal,
                errorText: _galat,
              ),
            ),
            if (_pakaiDompet) ...[
              const SizedBox(height: Spacing.md),
              Text(
                widget.arah == ArahDana.keluar
                    ? 'Kembalikan ke dompet'
                    : 'Sumber dana',
                style: tema.textTheme.labelMedium,
              ),
              const SizedBox(height: Spacing.xs),
              dompet.maybeWhen(
                data: (daftar) => Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.sm,
                  children: [
                    ChoiceChip(
                      label: const Text('Tanpa dompet'),
                      selected: _walletId == null,
                      onSelected: (_) => setState(() => _walletId = null),
                    ),
                    for (final d in daftar)
                      ChoiceChip(
                        label: Text(d.nama),
                        selected: _walletId == d.id,
                        onSelected: (_) => setState(() => _walletId = d.id),
                      ),
                  ],
                ),
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                _walletId == null
                    ? 'Tanpa dompet: saldo dompet tidak berubah, hanya progres '
                          'target yang tercatat.'
                    : widget.arah == ArahDana.keluar
                    ? 'Dana dikembalikan ke dompet yang dipilih.'
                    : 'Dana dicatat sebagai keluar dari dompet yang dipilih.',
                style: tema.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: Spacing.lg),
            FilledButton(
              onPressed: _sibuk ? null : _simpan,
              child: Text(_sibuk ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Riwayat setoran dan penarikan sebuah target.
///
/// Riwayat dimuat bertahap 30 baris. Target yang dipakai bertahun-tahun bisa
/// punya ribuan setoran; memuat semuanya sekaligus membuat lembar ini lambat
/// dibuka dan boros memori, sedangkan daftar yang hanya bisa digulir tanpa
/// henti juga menyulitkan pengguna melihat awal riwayatnya.
class _SheetRiwayat extends ConsumerStatefulWidget {
  const _SheetRiwayat({required this.goal});

  final TargetTabungan goal;

  @override
  ConsumerState<_SheetRiwayat> createState() => _SheetRiwayatState();
}

class _SheetRiwayatState extends ConsumerState<_SheetRiwayat> {
  static const int _tahap = 30;

  int _batas = _tahap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final riwayat = ref.watch(
      riwayatTargetProvider((goalId: widget.goal.id, batas: _batas)),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, kontrol) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              Spacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Riwayat: ${widget.goal.nama}',
                        style: tema.textTheme.titleMedium,
                      ),
                      Text(
                        'Menghapus catatan mengembalikan dananya ke dompet asal.',
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                  tooltip: 'Tutup',
                ),
              ],
            ),
          ),
          Expanded(
            child: riwayat.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) =>
                  const Center(child: Text('Riwayat tidak dapat dimuat.')),
              data: (semua) {
                if (semua.isEmpty) {
                  return const Center(child: Text('Belum ada catatan.'));
                }

                // `semua` sudah dibatasi `_batas`, jadi selama jumlahnya
                // pas dengan batas, kemungkinan ada baris lain di bawahnya.
                final masihAda = semua.length >= _batas;
                final baris = semua;

                return ListView.separated(
                  controller: kontrol,
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    0,
                    Spacing.lg,
                    Spacing.xl,
                  ),
                  itemCount: baris.length + (masihAda ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: Spacing.sm),
                  itemBuilder: (context, i) {
                    if (i == baris.length) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.only(top: Spacing.sm),
                          child: TextButton.icon(
                            onPressed: () => setState(() => _batas += _tahap),
                            icon: const Icon(Icons.expand_more, size: 18),
                            label: const Text('Muat 30 catatan lagi'),
                          ),
                        ),
                      );
                    }

                    final b = baris[i];
                    final masuk = b.setoran.nominal >= 0;
                    final nominal = b.setoran.nominal.abs();
                    final waktu = DateTime.fromMillisecondsSinceEpoch(
                      b.setoran.terjadiPada,
                    );

                    return _KartuSetoran(
                      judul: masuk ? 'Setoran' : 'Penarikan',
                      nominal: nominal,
                      masuk: masuk,
                      keterangan: [
                        '${formatTanggalLengkap(waktu)} · ${formatJam(waktu)}',
                        if (b.namaDompet != null) b.namaDompet!,
                        if (b.setoran.catatan != null &&
                            b.setoran.catatan!.isNotEmpty)
                          b.setoran.catatan!,
                        if (b.setoran.walletId == null &&
                            b.setoran.nominal >= 0)
                          'tanpa asal dompet',
                      ].join(' · '),
                      onHapus: () async {
                        final yakin = await konfirmasiSederhana(
                          context,
                          judul: 'Hapus catatan ini?',
                          pesan: masuk
                              ? 'Dana setoran dikeluarkan dari target. Bila '
                                    'bersumber dari dompet, saldo dompet '
                                    'dikembalikan.'
                              : 'Penarikan dibatalkan dan dananya kembali ke '
                                    'target.',
                        );
                        if (!yakin) return;
                        final repo = await ref.read(
                          goalRepositoryProvider.future,
                        );
                        await repo.hapusSetoran(b.setoran.id);
                        await sinkronkanWidget(ref);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris catatan setoran pada lembar riwayat.
class _KartuSetoran extends StatelessWidget {
  const _KartuSetoran({
    required this.judul,
    required this.nominal,
    required this.masuk,
    required this.keterangan,
    required this.onHapus,
  });

  final String judul;
  final int nominal;
  final bool masuk;
  final String keterangan;
  final VoidCallback onHapus;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = masuk ? tema.colorScheme.primary : tema.colorScheme.error;

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.kartu),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Row(
        children: [
          Icon(
            masuk ? Icons.south_west : Icons.north_east,
            size: 20,
            color: warna,
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(judul, style: tema.textTheme.bodyMedium),
                Text(keterangan, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Spacing.sm),
          Text(
            '${masuk ? '+' : '-'}${formatRupiah(nominal)}',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: warna,
              fontWeight: FontWeight.w600,
            ),
          ),
          IconButton(
            onPressed: onHapus,
            icon: const Icon(Icons.delete_outline, size: 18),
            tooltip: 'Hapus catatan',
            color: tema.colorScheme.error,
          ),
        ],
      ),
    );
  }
}
