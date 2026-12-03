import 'package:material_ui/material_ui.dart';

import '../../../core/db/tables.dart';
import '../../../core/format/ikon.dart';
import '../../../core/format/rupiah.dart';
import '../../../core/format/tanggal.dart';
import '../../../core/theme/metrics.dart';
import '../data/transaction_repository.dart';

/// Satu baris transaksi di Beranda dan Riwayat.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.baris, this.onTap});

  final BarisTransaksi baris;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pemasukan = baris.transaksi.tipe == TipeTransaksi.pemasukan;
    final penyesuaian = baris.transaksi.sumber == SumberTransaksi.penyesuaian;
    final warna = penyesuaian
        ? tema.colorScheme.onSurfaceVariant
        : (pemasukan ? tema.colorScheme.secondary : tema.colorScheme.error);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.kontrol),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: Spacing.md,
          horizontal: Spacing.xs,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Color(baris.kategori.warna).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Radii.kontrol),
              ),
              child: Icon(
                ikonDari(baris.kategori.ikon),
                size: 20,
                color: Color(baris.kategori.warna),
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    baris.kategori.nama,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            // Sumber dana bisa dompet atau tabungan. Nama target
                            // disebut apa adanya supaya jelas uangnya diambil
                            // dari mana.
                            baris.dompet?.nama ??
                                baris.tabungan?.nama ??
                                'Sumber dihapus',
                            if (baris.transaksi.catatan?.isNotEmpty ?? false)
                              baris.transaksi.catatan!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      // Jam punya tempat sendiri dan tidak ikut dipotong:
                      // kalau digabung dalam satu baris, dompet dan catatan
                      // yang panjang mendorongnya sampai tersisa "09…".
                      Text(
                        formatJam(
                          DateTime.fromMillisecondsSinceEpoch(
                            baris.transaksi.terjadiPada,
                          ),
                        ),
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Text(
              // Penyesuaian bukan pemasukan/pengeluaran: tandanya "±" dan
              // warnanya netral supaya tidak terbaca sebagai belanja.
              penyesuaian
                  ? '±${formatRupiah(baris.transaksi.nominal)}'
                  : formatRupiahBertanda(
                      baris.transaksi.nominal,
                      pemasukan: pemasukan,
                    ),
              style: tema.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: warna,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
