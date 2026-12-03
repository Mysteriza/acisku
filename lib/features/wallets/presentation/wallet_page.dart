import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

/// Daftar dompet dengan urutan yang bisa diatur.
///
/// Urutan di sini adalah urutan kartu pada deret saldo di Beranda: Total Saldo
/// selalu pertama, lalu dompet mengikuti urutan yang disimpan.
class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});

  Future<void> _bukaForm(
    BuildContext context, {
    Dompet? awal,
    int saldoSaatIni = 0,
  }) => tampilkanFormDompet(context, awal: awal, saldoSaatIni: saldoSaatIni);

  Future<void> _pindahkan(
    WidgetRef ref,
    List<Dompet> daftar,
    int lama,
    int baru,
  ) async {
    // onReorderItem sudah menyesuaikan indeks tujuan setelah item lama dicabut.
    if (baru == lama) return;
    final urut = [...daftar];
    final dipindah = urut.removeAt(lama);
    urut.insert(baru, dipindah);
    final repo = await ref.read(walletRepositoryProvider.future);
    await repo.simpanUrutan([for (final d in urut) d.id]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final dompet = ref.watch(dompetAktifProvider);
    final saldo = ref.watch(saldoDompetProvider).value ?? const <SaldoDompet>[];
    final peta = {for (final s in saldo) s.walletId: s.saldo};

    return Scaffold(
      appBar: AppBar(title: const Text('Dompet')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _bukaForm(context),
        tooltip: 'Tambah dompet',
        child: const Icon(Icons.add),
      ),
      body: dompet.when(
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
                onAksi: () => _bukaForm(context),
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.sm,
              Spacing.lg,
              Spacing.xxl + 64,
            ),
            buildDefaultDragHandles: false,
            itemCount: daftar.length,
            onReorderItem: (lama, baru) => _pindahkan(ref, daftar, lama, baru),
            itemBuilder: (context, i) {
              final d = daftar[i];
              final saldoDompet = peta[d.id] ?? d.saldoAwal;
              return SwipeHapus(
                key: ValueKey(d.id),
                itemKey: ValueKey('dompet-${d.id}'),
                konfirmasi: () async {
                  final repo = await ref.read(walletRepositoryProvider.future);
                  final jumlah = await repo.jumlahTransaksi(d.id);
                  if (!context.mounted) return false;
                  return konfirmasiHapusDompet(
                    context,
                    jumlah,
                    saldo: saldoDompet,
                  );
                },
                hapus: () async {
                  final repo = await ref.read(walletRepositoryProvider.future);
                  await repo.hapus(d.id);
                  await sinkronkanWidget(ref);
                },
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: Spacing.xs,
                  ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(d.warna).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(Radii.kontrol),
                    ),
                    child: Icon(
                      ikonDari(d.ikon),
                      size: 20,
                      color: Color(d.warna),
                    ),
                  ),
                  title: Text(d.nama),
                  subtitle: Text(labelTipe(d.tipe)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatRupiah(saldoDompet),
                        style: tema.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: Spacing.xs,
                            vertical: Spacing.sm,
                          ),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                    ],
                  ),
                  onTap: () =>
                      _bukaForm(context, awal: d, saldoSaatIni: saldoDompet),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
