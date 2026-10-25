import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Kelola dompet: daftar, tambah, ubah, hapus.
class WalletFormPage extends ConsumerWidget {
  const WalletFormPage({super.key, this.dompet});

  final Dompet? dompet;

  Future<void> _buka(BuildContext context, {Dompet? awal}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
            return const Center(child: Text('Belum ada dompet.'));
          }
          final peta = {
            for (final s in saldo.value ?? const []) s.walletId: s.saldo,
          };
          return ListView.separated(
            padding: const EdgeInsets.all(Spacing.lg),
            itemCount: daftar.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (_, i) {
              final d = daftar[i];
              return ListTile(
                leading: Icon(ikonDari(d.ikon), color: Color(d.warna)),
                title: Text(d.nama),
                subtitle: Text(
                  '${d.tipe} · ${formatRupiah(peta[d.id] ?? d.saldoAwal)}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Ubah',
                  onPressed: () => _buka(context, awal: d),
                ),
              );
            },
          );
        },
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
            Wrap(
              spacing: Spacing.sm,
              children: [
                for (final t in TipeDompet.semua)
                  ChoiceChip(
                    label: Text(t),
                    selected: _tipe == t,
                    onSelected: (_) => setState(() => _tipe = t),
                  ),
              ],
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
            const SizedBox(height: Spacing.md),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final nama in ikonTersedia)
                  ChoiceChip(
                    label: Icon(ikonDari(nama), size: 18),
                    selected: _ikon == nama,
                    onSelected: (_) => setState(() => _ikon = nama),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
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
