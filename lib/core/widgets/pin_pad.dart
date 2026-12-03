import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Tombol angka dan indikator titik untuk layar PIN.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.panjang,
    required this.terisi,
    required this.onKetik,
    required this.onHapus,
    this.onBiometrik,
    this.galat,
    this.nonaktif = false,
    this.ukuranTombol = 72,
    this.padat = false,
  });

  final int panjang;
  final int terisi;
  final ValueChanged<String> onKetik;
  final VoidCallback onHapus;

  /// Bila diisi, tombol sidik jari mengisi slot di kiri angka 0.
  final VoidCallback? onBiometrik;

  final String? galat;
  final bool nonaktif;

  /// Sisi tombol angka. Diperkecil di layar mendatar supaya seluruh papan muat.
  final double ukuranTombol;

  /// Jarak antarbaris dan antartombol diperapat, dipakai bersama
  /// [ukuranTombol] kecil di layar mendatar.
  final bool padat;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warnaGaris = tema.colorScheme.outline;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < panjang; i++)
              AnimatedContainer(
                duration: Motion.standar,
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < terisi
                      ? tema.colorScheme.primary
                      : Colors.transparent,
                  border: Border.all(color: warnaGaris, width: 1.5),
                ),
              ),
          ],
        ),
        SizedBox(height: padat ? Spacing.xs : Spacing.md),
        SizedBox(
          height: padat ? 16 : 20,
          child: galat == null
              ? null
              : Text(
                  galat!,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
        ),
        SizedBox(height: padat ? Spacing.xs : Spacing.md),
        for (final baris in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '<'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final tombol in baris)
                Padding(
                  padding: EdgeInsets.all(padat ? Spacing.xs : Spacing.sm),
                  child: _Tombol(
                    label: tombol,
                    // Slot kiri angka 0 dipakai tombol sidik jari bila aktif.
                    ikon: tombol.isEmpty ? Icons.fingerprint : null,
                    tooltip: tombol.isEmpty ? 'Gunakan sidik jari' : null,
                    nonaktif: nonaktif,
                    ukuran: ukuranTombol,
                    onTap: tombol.isEmpty
                        ? onBiometrik
                        : tombol == '<'
                        ? onHapus
                        : () => onKetik(tombol),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Tombol extends StatelessWidget {
  const _Tombol({
    required this.label,
    required this.nonaktif,
    required this.onTap,
    this.ikon,
    this.tooltip,
    this.ukuran = 72,
  });

  final String label;
  final bool nonaktif;
  final double ukuran;
  final VoidCallback? onTap;
  final IconData? ikon;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Slot kosong tanpa aksi (mis. sidik jari tidak aktif): sisakan ruang
    // supaya tata letak tombol tidak bergeser.
    if (label.isEmpty && (ikon == null || onTap == null)) {
      return SizedBox(width: ukuran, height: ukuran);
    }

    final isi = SizedBox(
      width: ukuran,
      height: ukuran,
      child: Material(
        color: tema.colorScheme.surfaceContainer,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: nonaktif ? null : onTap,
          child: Center(
            child: ikon != null
                ? Icon(ikon, size: 26, color: tema.colorScheme.primary)
                : label == '<'
                ? Icon(
                    Icons.backspace_outlined,
                    size: 22,
                    color: tema.colorScheme.onSurfaceVariant,
                  )
                : Text(
                    label,
                    style: tema.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );

    final pesan = tooltip;
    if (pesan == null) return isi;
    return Tooltip(message: pesan, child: isi);
  }
}
