import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Membuka lembar tambah dana untuk [goal].
///
/// Mengembalikan `true` bila dana benar-benar tersimpan. Dipakai dari halaman
/// Target Tabungan dan dari kartu target di Beranda, sehingga keduanya
/// berperilaku sama.
Future<bool> tampilkanTambahDana(
  BuildContext context,
  TargetTabungan goal,
) async {
  final hasil = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => TambahDanaSheet(goal: goal),
  );
  return hasil == true;
}

/// Lembar tambah dana. Dompet sumber bersifat opsional.
class TambahDanaSheet extends ConsumerStatefulWidget {
  const TambahDanaSheet({super.key, required this.goal});

  final TargetTabungan goal;

  @override
  ConsumerState<TambahDanaSheet> createState() => _TambahDanaSheetState();
}

class _TambahDanaSheetState extends ConsumerState<TambahDanaSheet> {
  final _nominal = TextEditingController();

  /// `null` berarti dana dicatat tanpa memotong saldo dompet mana pun.
  String? _walletId;
  bool _sibuk = false;

  @override
  void dispose() {
    _nominal.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nominal = parseRupiah(_nominal.text) ?? 0;
    if (nominal <= 0 || _sibuk) return;

    setState(() => _sibuk = true);
    final repo = await ref.read(goalRepositoryProvider.future);
    await repo.tambahDana(
      goalId: widget.goal.id,
      walletId: _walletId,
      nominal: nominal,
    );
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
              'Tambah dana: ${widget.goal.nama}',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nominal,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(labelText: 'Nominal'),
            ),
            const SizedBox(height: Spacing.md),
            Text('Sumber dana', style: tema.textTheme.labelMedium),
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
                  ? 'Tanpa dompet: saldo dompet tidak berubah, dana hanya '
                        'tercatat sebagai progres target.'
                  : 'Dana dicatat sebagai keluar dari dompet yang dipilih.',
              style: tema.textTheme.bodySmall,
            ),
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
