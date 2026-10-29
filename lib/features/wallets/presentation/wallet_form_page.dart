import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/label_tipe_dompet.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/komponen.dart';
import '../../../core/widgets/swipe_hapus.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import 'dompet_sheet.dart';

/// Kelola dompet: daftar, tambah, ubah, hapus.
///
/// Geser baris ke kiri untuk menghapus; ketuk baris untuk mengubah nama, jenis,
/// saldo, ikon, dan warnanya.
class WalletFormPage extends ConsumerWidget {
  const WalletFormPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dompetSemua = ref.watch(dompetSemuaProvider);
    final saldo = ref.watch(saldoDompetProvider);
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Dompet')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => tampilkanFormDompet(context),
        icon: const Icon(Icons.add),
        label: const Text('Dompet'),
      ),
      body: dompetSemua.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Dompet tidak dapat dimuat.')),
        data: (daftar) {
          if (daftar.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: KosongSeksi(
                ikon: Icons.account_balance_wallet_outlined,
                judul: 'Belum ada dompet',
                keterangan:
                    'Dompet dipakai untuk mencatat ke mana uang masuk dan '
                    'keluar.',
                aksi: 'Buat dompet',
                onAksi: () => tampilkanFormDompet(context),
              ),
            );
          }
          final peta = {
            for (final s in saldo.value ?? const []) s.walletId: s.saldo,
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.lg,
              Spacing.lg,
              96,
            ),
            children: [
              Text(
                'Geser baris ke kiri untuk menghapus.',
                style: tema.textTheme.bodySmall,
              ),
              const SizedBox(height: Spacing.md),
              for (final d in daftar)
                Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.sm),
                  child: SwipeHapus(
                    itemKey: ValueKey('dompet-${d.id}'),
                    konfirmasi: () async {
                      final repo = await ref.read(
                        walletRepositoryProvider.future,
                      );
                      final jumlah = await repo.jumlahTransaksi(d.id);
                      if (!context.mounted) return false;
                      return konfirmasiHapusDompet(
                        context,
                        jumlah,
                        saldo: peta[d.id] ?? d.saldoAwal,
                      );
                    },
                    hapus: () async {
                      final repo = await ref.read(
                        walletRepositoryProvider.future,
                      );
                      await repo.hapus(d.id);
                      await sinkronkanWidget(ref);
                    },
                    child: _BarisDompet(
                      dompet: d,
                      saldo: peta[d.id] ?? d.saldoAwal,
                      onTap: () => tampilkanFormDompet(
                        context,
                        awal: d,
                        saldoSaatIni: peta[d.id] ?? d.saldoAwal,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Satu baris dompet: lencana ikon berwarna, nama, jenis, dan saldonya.
class _BarisDompet extends StatelessWidget {
  const _BarisDompet({
    required this.dompet,
    required this.saldo,
    required this.onTap,
  });

  final Dompet dompet;
  final int saldo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = Color(dompet.warna);

    return KartuLembut(
      padding: const EdgeInsets.all(Spacing.md),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: warna.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(ikonDari(dompet.ikon), size: 20, color: warna),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dompet.nama, style: tema.textTheme.bodyLarge),
                Text(
                  '${labelTipe(dompet.tipe)} · ${formatRupiah(saldo)}',
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            size: 20,
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
