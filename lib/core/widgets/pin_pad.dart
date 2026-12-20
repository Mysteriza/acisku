import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Number buttons and dot indicators for PIN screen.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.length,
    required this.filled,
    required this.onType,
    required this.onDelete,
    this.onBiometric,
    this.error,
    this.disabled = false,
    this.sizeButton = 72,
    this.dense = false,
  });

  final int length;
  final int filled;
  final ValueChanged<String> onType;
  final VoidCallback onDelete;

  /// When filled, the fingerprint button fills the slot to the left of number 0.
  final VoidCallback? onBiometric;

  final String? error;
  final bool disabled;

  /// Number pad side. Zoomed out on a horizontal screen to fit the entire board.
  final double sizeButton;

  /// The distance between lines and between buttons is narrowed, used together
  /// [Button size] is small on a horizontal screen.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final colorLine = themeData.colorScheme.outline;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < length; i++)
              AnimatedContainer(
                duration: Motion.standard,
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filled
                      ? themeData.colorScheme.primary
                      : Colors.transparent,
                  border: Border.all(color: colorLine, width: 1.5),
                ),
              ),
          ],
        ),
        SizedBox(height: dense ? Spacing.xs : Spacing.md),
        SizedBox(
          height: dense ? 16 : 20,
          child: error == null
              ? null
              : Text(
                  error!,
                  style: themeData.textTheme.bodySmall?.copyWith(
                    color: themeData.colorScheme.error,
                  ),
                ),
        ),
        SizedBox(height: dense ? Spacing.xs : Spacing.md),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '<'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final button in row)
                Padding(
                  padding: EdgeInsets.all(dense ? Spacing.xs : Spacing.sm),
                  child: _Button(
                    label: button,
                    // The left slot number 0 is used by the fingerprint button when active.
                    icon: button.isEmpty ? Icons.fingerprint : null,
                    tooltip: button.isEmpty ? 'Gunakan sidik jari' : null,
                    disabled: disabled,
                    size: sizeButton,
                    onTap: button.isEmpty
                        ? onBiometric
                        : button == '<'
                        ? onDelete
                        : () => onType(button),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.disabled,
    required this.onTap,
    this.icon,
    this.tooltip,
    this.size = 72,
  });

  final String label;
  final bool disabled;
  final double size;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    // Empty slot with no action (e.g. fingerprint inactive): leave space
    // so that the button layout does not shift.
    if (label.isEmpty && (icon == null || onTap == null)) {
      return SizedBox(width: size, height: size);
    }

    final content = SizedBox(
      width: size,
      height: size,
      child: Material(
        color: themeData.colorScheme.surfaceContainer,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onTap,
          child: Center(
            child: icon != null
                ? Icon(icon, size: 26, color: themeData.colorScheme.primary)
                : label == '<'
                ? Icon(
                    Icons.backspace_outlined,
                    size: 22,
                    color: themeData.colorScheme.onSurfaceVariant,
                  )
                : Text(
                    label,
                    style: themeData.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );

    final message = tooltip;
    if (message == null) return content;
    return Tooltip(message: message, child: content);
  }
}
