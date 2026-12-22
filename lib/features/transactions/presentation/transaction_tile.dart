import 'package:material_ui/material_ui.dart';

import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/metrics.dart';
import '../data/transaction_repository.dart';

/// One transaction line in Home and History.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.row, this.onTap});

  final RowTransaction row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final income = row.transaction.type == TransactionType.income;
    final adjustment = row.transaction.source == TransactionSource.adjustment;
    final color = adjustment
        ? themeData.colorScheme.onSurfaceVariant
        : (income
              ? themeData.colorScheme.secondary
              : themeData.colorScheme.error);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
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
                color: Color(row.category.color).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: Icon(
                iconFrom(row.category.icon),
                size: 20,
                color: Color(row.category.color),
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.category.name,
                    style: themeData.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            // The source of funds can be a wallet or savings. Target name
                            // stated as is so that it is clear that the money was taken
                            // from where.
                            row.wallet?.name ??
                                row.savings?.name ??
                                'Sumber dihapus',
                            if (row.transaction.note?.isNotEmpty ?? false)
                              row.transaction.note!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: themeData.textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      // The clock has its own place and is not included in the cut:
                      // if combined in one line, wallet and note
                      // the long one pushes it until we are left with "09…".
                      Text(
                        formatHour(
                          DateTime.fromMillisecondsSinceEpoch(
                            row.transaction.occurredAt,
                          ),
                        ),
                        style: themeData.textTheme.bodySmall?.copyWith(
                          color: themeData.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Text(
              // Non-income/expenditure adjustments: the sign is "±" and
              // the colors are neutral so it doesn't read as shopping.
              adjustment
                  ? '±${formatRupiah(row.transaction.amount)}'
                  : formatRupiahMarked(row.transaction.amount, income: income),
              style: (themeData.textTheme.bodyLarge ?? const TextStyle())
                  .copyWith(fontWeight: FontWeight.w600, color: color)
                  .tabular,
            ),
          ],
        ),
      ),
    );
  }
}
