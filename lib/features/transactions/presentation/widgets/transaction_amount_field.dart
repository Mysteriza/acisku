import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/format/format.dart';
import '../../../../core/format/rupiah_input_formatter.dart';
import '../../../../core/theme/metrics.dart';
import '../../../../core/widgets/components.dart';

/// Large numeric amount input at the top of the transaction form.
class TransactionAmountField extends StatelessWidget {
  const TransactionAmountField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.md,
      ),
      child: Column(
        children: [
          Text(
            'JUMLAH',
            style: themeData.textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1,
              color: themeData.colorScheme.onSurfaceVariant,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    const RupiahInputFormatter(),
                  ],
                  style: themeData.textTheme.displaySmall,
                  decoration: const InputDecoration(
                    hintText: '0',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (text) {
                    onChanged(parseRupiah(text) ?? 0);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
