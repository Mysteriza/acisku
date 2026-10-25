import 'package:flutter/material.dart';

import '../theme/metrics.dart';

/// Tombol angka dan indikator titik untuk layar PIN.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.panjang,
    required this.terisi,
    required this.onKetik,
    required this.onHapus,
    this.galat,
    this.nonaktif = false,
  });

  final int panjang;
  final int terisi;
  final ValueChanged<String> onKetik;
  final VoidCallback onHapus;
  final String? galat;
  final bool nonaktif;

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
        const SizedBox(height: Spacing.md),
        SizedBox(
          height: 20,
          child: galat == null
              ? null
              : Text(
                  galat!,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
        ),
        const SizedBox(height: Spacing.md),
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
                  padding: const EdgeInsets.all(Spacing.sm),
                  child: _Tombol(
                    label: tombol,
                    nonaktif: nonaktif,
                    onTap: tombol.isEmpty
                        ? null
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
  });

  final String label;
  final bool nonaktif;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (label.isEmpty) {
      return const SizedBox(width: 72, height: 72);
    }

    return SizedBox(
      width: 72,
      height: 72,
      child: Material(
        color: tema.colorScheme.surfaceContainer,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: nonaktif ? null : onTap,
          child: Center(
            child: label == '<'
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
  }
}
