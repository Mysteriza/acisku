import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/db/tables.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../data/transaction_repository.dart';
import 'add_transaction_page.dart';
import 'transaction_tile.dart';

final _filterProvider =
    StreamProvider.autoDispose<List<BarisTransaksi>>((ref) {
  final kata = ref.watch(_kataProvider);
  final tipe = ref.watch(_tipeProvider);
  final wallet = ref.watch(_walletProvider);
  final repo = ref.watch(transactionRepositoryProvider);

  return repo.when(
    data: (r) => r.cari(kata: kata, tipe: tipe, walletId: wallet),
    loading: () => const Stream.empty(),
    error: (_, _) => Stream.value(const <BarisTransaksi>[]),
  );
});

final _kataProvider = StateProvider.autoDispose<String>((ref) => '');
final _tipeProvider = StateProvider.autoDispose<String?>((ref) => null);
final _walletProvider = StateProvider.autoDispose<String?>((ref) => null);

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _cari = TextEditingController();

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasil = ref.watch(_filterProvider);
    final dompet = ref.watch(dompetSemuaProvider);
    final tipe = ref.watch(_tipeProvider);
    final wallet = ref.watch(_walletProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.sm,
              Spacing.lg,
              Spacing.sm,
            ),
            child: TextField(
              controller: _cari,
              decoration: const InputDecoration(
                hintText: 'Cari catatan, kategori, atau dompet',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (nilai) => ref.read(_kataProvider.notifier).state = nilai,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Pengeluaran'),
                  selected: tipe == TipeTransaksi.pengeluaran,
                  onSelected: (pilih) => ref.read(_tipeProvider.notifier).state =
                      pilih ? TipeTransaksi.pengeluaran : null,
                ),
                const SizedBox(width: Spacing.sm),
                FilterChip(
                  label: const Text('Pemasukan'),
                  selected: tipe == TipeTransaksi.pemasukan,
                  onSelected: (pilih) => ref.read(_tipeProvider.notifier).state =
                      pilih ? TipeTransaksi.pemasukan : null,
                ),
                const SizedBox(width: Spacing.sm),
                dompet.maybeWhen(
                  data: (daftar) => Wrap(
                    spacing: Spacing.sm,
                    children: [
                      for (final d in daftar)
                        FilterChip(
                          label: Text(d.nama),
                          selected: wallet == d.id,
                          onSelected: (pilih) =>
                              ref.read(_walletProvider.notifier).state =
                                  pilih ? d.id : null,
                        ),
                    ],
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.sm),
          Expanded(
            child: hasil.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Center(
                child: Text('Riwayat tidak dapat dimuat.'),
              ),
              data: (baris) {
                if (baris.isEmpty) {
                  return Center(
                    child: Text(
                      _cari.text.isEmpty && tipe == null && wallet == null
                          ? 'Belum ada transaksi.'
                          : 'Tidak ada hasil untuk filter ini.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.lg,
                    0,
                    Spacing.lg,
                    Spacing.xxl,
                  ),
                  itemCount: baris.length,
                  itemBuilder: (_, i) {
                    final b = baris[i];
                    return TransactionTile(
                      baris: b,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AddTransactionPage(transaksiId: b.transaksi.id),
                        ),
                      ),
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
