import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../data/goal_repository.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/konfirmasi_hapus.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Kelola target tabungan beserta setoran dananya.
class GoalFormPage extends ConsumerWidget {
  const GoalFormPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(targetProvider);
    final progres = ref.watch(progresTargetProvider);
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Target Tabungan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const _SheetTarget(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Target'),
      ),
      body: target.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Target tidak dapat dimuat.')),
        data: (daftar) {
          if (daftar.isEmpty) {
            return const Center(child: Text('Belum ada target tabungan.'));
          }

          final petaTarget = {
            for (final p in progres.value ?? const <ProgresTarget>[])
              p.target: p.terkumpul,
          };

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              96,
            ),
            itemCount: daftar.length,
            itemBuilder: (_, i) {
              final g = daftar[i];
              final terkumpul = petaTarget[g.targetNominal] ?? 0;
              final rasio = g.targetNominal == 0
                  ? 0.0
                  : (terkumpul / g.targetNominal).clamp(0.0, 1.0);

              return Card(
                margin: const EdgeInsets.only(bottom: Spacing.md),
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(ikonDari(g.ikon), size: 18),
                          const SizedBox(width: Spacing.xs),
                          Expanded(
                            child: Text(
                              g.nama,
                              style: tema.textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            '${(rasio * 100).toStringAsFixed(2)}%',
                            style: tema.textTheme.labelMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.sm),
                      LinearProgressIndicator(value: rasio, minHeight: 6),
                      const SizedBox(height: Spacing.sm),
                      Text(
                        '${formatRupiah(terkumpul)} dari ${formatRupiah(g.targetNominal)}',
                        style: tema.textTheme.bodySmall,
                      ),
                      const SizedBox(height: Spacing.xs),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => _SheetDana(goal: g),
                            ),
                            child: const Text('Tambah dana'),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Hapus target',
                            onPressed: () async {
                              final yakin = await konfirmasiSederhana(
                                context,
                                judul: 'Hapus target?',
                                pesan:
                                    'Setoran yang sudah tercatat tetap '
                                    'tersimpan di riwayat dompet.',
                              );
                              if (!yakin) return;
                              final repo = await ref.read(
                                goalRepositoryProvider.future,
                              );
                              await repo.hapus(g.id);
                            },
                            icon: Icon(
                              Icons.delete_outline,
                              color: tema.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _SheetTarget extends ConsumerStatefulWidget {
  const _SheetTarget();

  @override
  ConsumerState<_SheetTarget> createState() => _SheetTargetState();
}

class _SheetTargetState extends ConsumerState<_SheetTarget> {
  final _nama = TextEditingController();
  final _target = TextEditingController();
  String _ikon = 'savings';

  @override
  void dispose() {
    _nama.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nama = _nama.text.trim();
    final nominal = parseRupiah(_target.text) ?? 0;
    if (nama.isEmpty || nominal <= 0) return;

    final repo = await ref.read(goalRepositoryProvider.future);
    await repo.simpan(
      nama: nama,
      targetNominal: nominal,
      ikon: _ikon,
      warna: 0xFF1E6B4E,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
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
            Text('Target baru', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nama,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Nama target'),
            ),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Nominal target',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: Spacing.md),
            Wrap(
              spacing: Spacing.sm,
              children: [
                for (final nama in [
                  'savings',
                  'flight',
                  'laptop',
                  'two_wheeler',
                ])
                  ChoiceChip(
                    label: Icon(ikonDari(nama), size: 18),
                    selected: _ikon == nama,
                    onSelected: (_) => setState(() => _ikon = nama),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            FilledButton(onPressed: _simpan, child: const Text('Simpan')),
          ],
        ),
      ),
    );
  }
}

class _SheetDana extends ConsumerStatefulWidget {
  const _SheetDana({required this.goal});

  final TargetTabungan goal;

  @override
  ConsumerState<_SheetDana> createState() => _SheetDanaState();
}

class _SheetDanaState extends ConsumerState<_SheetDana> {
  final _nominal = TextEditingController();
  String? _walletId;

  @override
  void dispose() {
    _nominal.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nominal = parseRupiah(_nominal.text) ?? 0;
    if (nominal <= 0 || _walletId == null) return;

    final repo = await ref.read(goalRepositoryProvider.future);
    await repo.tambahDana(
      goalId: widget.goal.id,
      walletId: _walletId!,
      nominal: nominal,
    );
    await sinkronkanWidget(ref);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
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
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _nominal,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Nominal',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: Spacing.md),
            dompet.maybeWhen(
              data: (daftar) => Wrap(
                spacing: Spacing.sm,
                children: [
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
            const SizedBox(height: Spacing.lg),
            FilledButton(onPressed: _simpan, child: const Text('Simpan')),
          ],
        ),
      ),
    );
  }
}
