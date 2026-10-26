import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Form transfer antar dompet.
///
/// Transfer hanya memindahkan dana, jadi tidak ada kategori yang dipilih dan
/// total saldo gabungan tidak berubah.
class TransferFormPage extends ConsumerStatefulWidget {
  const TransferFormPage({super.key});

  @override
  ConsumerState<TransferFormPage> createState() => _TransferFormPageState();
}

class _TransferFormPageState extends ConsumerState<TransferFormPage> {
  final _nominal = TextEditingController();
  final _catatan = TextEditingController();

  String? _dari;
  String? _ke;
  int _nilai = 0;
  DateTime _waktu = DateTime.now();
  bool _sibuk = false;

  bool get _valid =>
      _nilai > 0 && _dari != null && _ke != null && _dari != _ke && !_sibuk;

  @override
  void dispose() {
    _nominal.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _pilihWaktu() async {
    final tanggal = await showDatePicker(
      context: context,
      initialDate: _waktu,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('id', 'ID'),
    );
    if (tanggal == null || !mounted) return;

    final jam = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_waktu),
    );
    setState(() {
      _waktu = DateTime(
        tanggal.year,
        tanggal.month,
        tanggal.day,
        jam?.hour ?? _waktu.hour,
        jam?.minute ?? _waktu.minute,
      );
    });
  }

  Future<void> _simpan() async {
    if (!_valid) return;
    setState(() => _sibuk = true);

    try {
      final repo = await ref.read(transactionRepositoryProvider.future);
      await repo.simpanTransfer(
        dariWalletId: _dari!,
        keWalletId: _ke!,
        nominal: _nilai,
        catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
        terjadiPada: _waktu,
      );
      await sinkronkanWidget(ref);

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Transfer tersimpan.')));
    } on Object {
      if (!mounted) return;
      setState(() => _sibuk = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transfer gagal disimpan. Coba lagi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final dompet = ref.watch(dompetAktifProvider);
    final saldo = ref.watch(saldoDompetProvider);

    final saldoDari = saldo.maybeWhen(
      data: (daftar) => daftar
          .where((d) => d.walletId == _dari)
          .map((d) => d.saldo)
          .firstOrNull,
      orElse: () => null,
    );
    final saldoKurang =
        _dari != null && saldoDari != null && _nilai > saldoDari;

    return Scaffold(
      appBar: AppBar(title: const Text('Transfer Antar Dompet')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          Text('Dari dompet', style: tema.textTheme.labelMedium),
          const SizedBox(height: Spacing.xs),
          dompet.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Dompet tidak dapat dimuat.'),
            data: (daftar) {
              if (daftar.length < 2) {
                return Text(
                  'Transfer butuh minimal dua dompet. Buat dompet lain dulu.',
                  style: tema.textTheme.bodySmall,
                );
              }
              return Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                children: [
                  for (final d in daftar)
                    ChoiceChip(
                      label: Text(d.nama),
                      selected: _dari == d.id,
                      onSelected: (_) => setState(() {
                        _dari = d.id;
                        if (_ke == d.id) _ke = null;
                      }),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: Spacing.xl),
          Text('Ke dompet', style: tema.textTheme.labelMedium),
          const SizedBox(height: Spacing.xs),
          dompet.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Dompet tidak dapat dimuat.'),
            data: (daftar) => Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final d in daftar)
                  if (d.id != _dari)
                    ChoiceChip(
                      label: Text(d.nama),
                      selected: _ke == d.id,
                      onSelected: (_) => setState(() => _ke = d.id),
                    ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text('Nominal', style: tema.textTheme.labelMedium),
          const SizedBox(height: Spacing.xs),
          TextField(
            controller: _nominal,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              const RupiahInputFormatter(),
            ],
            style: tema.textTheme.displayLarge,
            // Tanpa `prefixText`: label "Rp" berukuran display membuat teksnya
            // nyaris tak terlihat sebelum kolom difokuskan, dan angka 0 jadi
            // tampak bergeser. Aplikasi ini hanya memakai Rupiah, jadi angka
            // kosong ditampilkan sebagai "0" besar seperti nominal asli.
            decoration: InputDecoration(
              hintText: '0',
              hintStyle: tema.textTheme.displayLarge?.copyWith(
                color: tema.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              ),
            ),
            onChanged: (teks) =>
                setState(() => _nilai = parseRupiah(teks) ?? 0),
          ),
          if (saldoKurang) ...[
            const SizedBox(height: Spacing.sm),
            Text(
              'Saldo ${_namaDompet(dompet, _dari)} hanya '
              '${formatRupiah(saldoDari)}. Transfer tetap bisa disimpan.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: Spacing.xl),
          TextField(
            controller: _catatan,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Catatan (opsional)',
              hintText: 'Misal: pindah ke dompet harian',
            ),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton.icon(
            onPressed: _pilihWaktu,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              '${formatTanggalPanjang(_waktu)} · ${formatJam(_waktu)}',
            ),
          ),
          const SizedBox(height: Spacing.xl),
          FilledButton(
            onPressed: _valid ? _simpan : null,
            child: Text(_sibuk ? 'Menyimpan…' : 'Simpan Transfer'),
          ),
        ],
      ),
    );
  }

  String _namaDompet(AsyncValue<List<Dompet>> dompet, String? id) {
    return dompet.maybeWhen(
      data: (daftar) =>
          daftar.where((d) => d.id == id).map((d) => d.nama).firstOrNull ??
          'dompet ini',
      orElse: () => 'dompet ini',
    );
  }
}
