import 'package:material_ui/material_ui.dart';

import '../../../core/format/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/metrics.dart';
import '../data/day_feed.dart';

/// One transfer line in the daily ledger: wallet-to-wallet, wallet-to-goal,
/// goal-to-wallet, or goal-to-goal.
class TransferTile extends StatelessWidget {
  const TransferTile({super.key, required this.entry});

  final TransferEntry entry;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final scheme = themeData.colorScheme;
    final cleanNote = entry.note?.trim();
    final subtitle = [
      '${entry.fromName} → ${entry.toName}',
      if (cleanNote != null && cleanNote.isNotEmpty) cleanNote,
    ].join(' · ');

    return Semantics(
      label:
          'Pindah saldo ${formatRupiah(entry.amount)} '
          'dari ${entry.fromName} ke ${entry.toName}',
      excludeSemantics: true,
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
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: Icon(
                Icons.swap_horiz_rounded,
                size: 20,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pindah saldo',
                    style: themeData.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: themeData.textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Text(
                        formatHour(entry.occurredAt),
                        style: themeData.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Text(
              formatRupiah(entry.amount),
              style: (themeData.textTheme.bodyLarge ?? const TextStyle())
                  .copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  )
                  .tabular,
            ),
          ],
        ),
      ),
    );
  }
}
