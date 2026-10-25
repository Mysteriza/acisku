import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/label_tipe_dompet.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/warna.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Kelola dompet: daftar, tambah, ubah, hapus.
class WalletFormPage extends ConsumerWidget {
  const WalletFormPage({super.key, this.dompet});

  final Dompet? dompet;

  Future<void> _buka(BuildContext context, {Dompet? awal}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Lembar bisa setinggi layar ketika daftar ikon dibuka, jadi judulnya
      // harus berhenti di bawah status bar.
      useSafeArea: true,
      builder: (_) => _SheetDompet(awal: awal),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dompetSemua = ref.watch(dompetSemuaProvider);
    final saldo = ref.watch(saldoDompetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Dompet')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _buka(context),
        icon: const Icon(Icons.add),
        label: const Text('Dompet'),
      ),
      body: dompetSemua.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Dompet tidak dapat dimuat.')),
        data: (daftar) {
          if (daftar.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(Spacing.lg),
              child: KosongSeksi(
                ikon: Icons.account_balance_wallet_outlined,
                judul: 'Belum ada dompet',
                keterangan: 'Tekan tombol Dompet untuk membuat dompet baru.',
              ),
            );
          }
          final peta = {
            for (final s in saldo.value ?? const []) s.walletId: s.saldo,
          };
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              96,
            ),
            itemCount: daftar.length,
            separatorBuilder: (_, _) => const SizedBox(height: Spacing.sm),
            itemBuilder: (_, i) {
              final d = daftar[i];
              final warna = Color(d.warna);

              return KartuLembut(
                padding: const EdgeInsets.all(Spacing.md),
                onTap: () => _buka(context, awal: d),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: warna.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(ikonDari(d.ikon), size: 20, color: warna),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.nama,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          Text(
                            '${labelTipe(d.tipe)} · '
                            '${formatRupiah(peta[d.id] ?? d.saldoAwal)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Bulatan kecil sebagai cuplikan warna aktif.
class _BulatanWarna extends StatelessWidget {
  const _BulatanWarna({required this.warna});

  final int warna;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: Color(warna),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
    );
  }
}

class _SheetDompet extends ConsumerStatefulWidget {
  const _SheetDompet({this.awal});

  final Dompet? awal;

  @override
  ConsumerState<_SheetDompet> createState() => _SheetDompetState();
}

class _SheetDompetState extends ConsumerState<_SheetDompet> {
  late final TextEditingController _nama;
  late final TextEditingController _saldo;
  late String _tipe;
  late String _ikon;
  late int _warna;
  bool _sibuk = false;
  bool _ikonTerbuka = false;
  bool _warnaTerbuka = false;

  @override
  void initState() {
    super.initState();
    _nama = TextEditingController(text: widget.awal?.nama ?? '');
    _saldo = TextEditingController(
      text: widget.awal == null
          ? ''
          : formatRupiah(widget.awal!.saldoAwal, denganSimbol: false),
    );
    _tipe = widget.awal?.tipe ?? TipeDompet.tunai;
    _ikon = widget.awal?.ikon ?? 'wallet';
    _warna = widget.awal?.warna ?? 0xFF1E6B4E;
  }

  @override
  void dispose() {
    _nama.dispose();
    _saldo.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nama = _nama.text.trim();
    if (nama.isEmpty || _sibuk) return;
    setState(() => _sibuk = true);

    final repo = await ref.read(walletRepositoryProvider.future);
    await repo.simpan(
      id: widget.awal?.id,
      nama: nama,
      tipe: _tipe,
      saldoAwal: parseRupiah(_saldo.text) ?? 0,
      ikon: _ikon,
      warna: _warna,
    );
    await sinkronkanWidget(ref);

    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _hapus() async {
    final repo = await ref.read(walletRepositoryProvider.future);
    final jumlah = await repo.jumlahTransaksi(widget.awal!.id);
    if (!mounted) return;

    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Hapus dompet?'),
        content: Text(
          jumlah > 0
              ? 'Dompet ini punya $jumlah transaksi. Transaksi tetap tersimpan, '
                    'tetapi dompet tidak muncul di pilihan baru.'
              : 'Dompet ini akan dihapus dari daftar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin != true) return;
    await repo.hapus(widget.awal!.id);
    await sinkronkanWidget(ref);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
              widget.awal == null ? 'Dompet baru' : 'Ubah dompet',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nama,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Nama dompet'),
            ),
            const SizedBox(height: Spacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _tipe,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jenis dompet'),
              items: [
                for (final t in labelTipeDompet.keys)
                  DropdownMenuItem(value: t, child: Text(labelTipe(t))),
              ],
              onChanged: (nilai) {
                if (nilai != null) setState(() => _tipe = nilai);
              },
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _saldo,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Saldo awal',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: Spacing.lg),
            BagianLipat(
              judul: 'Ikon',
              ringkasan: 'Ketuk untuk memilih',
              pratinjau: PetakIkon(
                ikon: _ikon,
                aktif: true,
                onTap: () => setState(() => _ikonTerbuka = !_ikonTerbuka),
              ),
              terbuka: _ikonTerbuka,
              onToggle: () => setState(() => _ikonTerbuka = !_ikonTerbuka),
              anak: PemilihIkon(
                aktif: _ikon,
                // Setelah dipilih, bagian dilipat kembali agar lembar tetap
                // ringkas dan tombol simpan tidak terdorong jauh ke bawah.
                onPilih: (nama) => setState(() {
                  _ikon = nama;
                  _ikonTerbuka = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            BagianLipat(
              judul: 'Warna',
              ringkasan: heksWarna(_warna),
              pratinjau: _BulatanWarna(warna: _warna),
              terbuka: _warnaTerbuka,
              onToggle: () => setState(() => _warnaTerbuka = !_warnaTerbuka),
              anak: PemilihWarna(
                aktif: _warna,
                onPilih: (warna) => setState(() {
                  _warna = warna;
                  _warnaTerbuka = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: _sibuk ? null : _simpan,
              child: Text(_sibuk ? 'Menyimpan…' : 'Simpan'),
            ),
            if (widget.awal != null)
              TextButton(
                onPressed: _sibuk ? null : _hapus,
                child: Text(
                  'Hapus dompet',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
