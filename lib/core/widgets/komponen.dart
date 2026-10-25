import 'package:flutter/material.dart';

import '../format/ikon.dart';
import '../theme/metrics.dart';

/// Kepala seksi: judul di kiri, aksi teks di kanan.
class KepalaSeksi extends StatelessWidget {
  const KepalaSeksi({
    super.key,
    required this.judul,
    this.aksi,
    this.onAksi,
    this.ikon,
    this.ikonAksi,
    this.onIkonAksi,
    this.tooltipIkonAksi,
  });

  final String judul;
  final String? aksi;
  final VoidCallback? onAksi;
  final IconData? ikon;
  final IconData? ikonAksi;
  final VoidCallback? onIkonAksi;
  final String? tooltipIkonAksi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        children: [
          if (ikon != null) ...[
            Icon(ikon, size: 18, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(width: Spacing.sm),
          ],
          Expanded(
            child: Text(judul, style: tema.textTheme.titleMedium),
          ),
          if (ikonAksi != null)
            IconButton(
              onPressed: onIkonAksi,
              tooltip: tooltipIkonAksi,
              // Latar tonal membuat ikon terbaca sebagai tombol, bukan glyph
              // yang menyelip di antara judul dan aksi teks.
              style: IconButton.styleFrom(
                backgroundColor: tema.colorScheme.surfaceContainerHigh,
                foregroundColor: tema.colorScheme.primary,
                padding: EdgeInsets.zero,
                minimumSize: const Size(32, 32),
                maximumSize: const Size(32, 32),
              ),
              icon: Icon(ikonAksi, size: 18),
            ),
          if (aksi != null)
            TextButton(
              onPressed: onAksi,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
              ),
              child: Text(aksi!),
            ),
        ],
      ),
    );
  }
}

/// Permukaan kartu: warna permukaan, garis tipis, sudut lembut.
class KartuLembut extends StatelessWidget {
  const KartuLembut({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Spacing.lg),
    this.warna,
    this.onTap,
    this.garis,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? warna;
  final Color? garis;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final isi = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: warna ?? tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: garis ?? tema.colorScheme.outline),
      ),
      child: child,
    );

    if (onTap == null) return isi;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sheet),
      child: isi,
    );
  }
}

/// Keadaan kosong satu seksi.
///
/// Disusun mendatar: lencana ikon di kiri, teks di kanan. Versi bertumpuk
/// sebelumnya memakan tinggi hampir dua ratus piksel untuk dua baris teks,
/// sehingga halaman penuh ruang kosong dan kartu terakhir tertutup tombol
/// tengah.
class KosongSeksi extends StatelessWidget {
  const KosongSeksi({
    super.key,
    required this.ikon,
    required this.judul,
    this.keterangan,
    this.aksi,
    this.onAksi,
  });

  final IconData ikon;
  final String judul;
  final String? keterangan;
  final String? aksi;
  final VoidCallback? onAksi;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return KartuLembut(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(
              ikon,
              size: 20,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(judul, style: tema.textTheme.bodyLarge),
                if (keterangan != null)
                  Text(keterangan!, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
          if (aksi != null)
            TextButton(
              onPressed: onAksi,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
              ),
              child: Text(aksi!),
            ),
        ],
      ),
    );
  }
}

/// Kotak ikon persegi yang bisa dipilih, gaya pemilih ikon dompet/kategori.
class PetakIkon extends StatelessWidget {
  const PetakIkon({
    super.key,
    required this.ikon,
    required this.aktif,
    required this.onTap,
  });

  final String ikon;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.kontrol),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: aktif
              ? tema.colorScheme.primaryContainer
              : tema.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.kontrol),
          border: Border.all(
            color: aktif ? tema.colorScheme.primary : tema.colorScheme.outline,
            width: aktif ? 2 : 1,
          ),
        ),
        child: Icon(
          ikonDari(ikon),
          size: 22,
          color: aktif
              ? tema.colorScheme.primary
              : tema.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Deret petak ikon yang bisa digulir.
class PemilihIkon extends StatelessWidget {
  const PemilihIkon({
    super.key,
    required this.aktif,
    required this.onPilih,
    this.daftar = ikonTersedia,
  });

  final String aktif;
  final ValueChanged<String> onPilih;
  final List<String> daftar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: daftar.length,
        separatorBuilder: (_, _) => const SizedBox(width: Spacing.sm),
        itemBuilder: (_, i) => PetakIkon(
          ikon: daftar[i],
          aktif: daftar[i] == aktif,
          onTap: () => onPilih(daftar[i]),
        ),
      ),
    );
  }
}

/// Warna yang boleh dipakai dompet dan kategori.
const List<int> warnaTersedia = [
  0xFF1E6B4E,
  0xFF2A8462,
  0xFFB4553C,
  0xFFA93B32,
  0xFF3C6E9B,
  0xFF8B5CB8,
  0xFFC2853A,
  0xFF4C7A6E,
];

/// Deret lingkaran warna dengan tanda centang pada pilihan aktif.
class PemilihWarna extends StatelessWidget {
  const PemilihWarna({
    super.key,
    required this.aktif,
    required this.onPilih,
    this.daftar = warnaTersedia,
  });

  final int aktif;
  final ValueChanged<int> onPilih;
  final List<int> daftar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      children: [
        for (final warna in daftar)
          InkWell(
            onTap: () => onPilih(warna),
            customBorder: const CircleBorder(),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Color(warna),
                shape: BoxShape.circle,
                border: warna == aktif
                    ? Border.all(color: tema.colorScheme.onSurface, width: 2)
                    : null,
              ),
              child: warna == aktif
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : null,
            ),
          ),
      ],
    );
  }
}
