import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format/format.dart';
import '../format/icons.dart';
import '../theme/metrics.dart';

/// Structured heading for a form or settings section.
///
/// Gives every group a clear primary title, optional helper subtitle and an
/// icon so users can tell section headers (for example "Dari" and "Ke") apart
/// from the smaller option-group labels inside them.
class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: Spacing.sm),
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final scheme = themeData.colorScheme;

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: scheme.outline),
              ),
              child: Icon(icon, size: 19, color: scheme.primary),
            ),
            const SizedBox(width: Spacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: themeData.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: themeData.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Section header: title on left, text action on right.
class HeadSection extends StatelessWidget {
  const HeadSection({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    this.icon,
    this.iconAction,
    this.onIconAction,
    this.tooltipIconAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;
  final IconData? iconAction;
  final VoidCallback? onIconAction;
  final String? tooltipIconAction;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: themeData.colorScheme.onSurfaceVariant),
            const SizedBox(width: Spacing.sm),
          ],
          Expanded(child: Text(title, style: themeData.textTheme.titleMedium)),
          if (iconAction != null)
            IconButton(
              onPressed: onIconAction,
              tooltip: tooltipIconAction,
              // The tonal background makes the icon read as a button, not a glyph
              // which slips between the title and the text action.
              style: IconButton.styleFrom(
                backgroundColor: themeData.colorScheme.surfaceContainerHigh,
                foregroundColor: themeData.colorScheme.primary,
                padding: EdgeInsets.zero,
                minimumSize: const Size(32, 32),
                maximumSize: const Size(32, 32),
              ),
              icon: Icon(iconAction, size: 18),
            ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Card surface: surface color, thin lines, soft corners.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Spacing.lg),
    this.color,
    this.onTap,
    this.line,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? themeData.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: line ?? themeData.colorScheme.outline),
      ),
      // Transparent material is required ListTile in the card: without this
      // The ink wash (ripple) is drawn under the color of the card so it doesn't
      // is ever seen, and Flutter issues a skeleton warning.
      child: Material(type: MaterialType.transparency, child: child),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sheet),
      child: content,
    );
  }
}

/// One section is empty.
///
/// Arranged horizontally: icon badge on left, text on right. Stacked version
/// previously took up almost two hundred pixels in height for two lines of text,
/// so the page is full of empty space and the last card is covered by the button
/// middle.
class EmptySection extends StatelessWidget {
  const EmptySection({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? description;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return SoftCard(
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
              color: themeData.colorScheme.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 20,
              color: themeData.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: themeData.textTheme.bodyLarge),
                if (description != null)
                  Text(description!, style: themeData.textTheme.bodySmall),
              ],
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.sm,
                  vertical: Spacing.xs,
                ),
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Selectable square icon box, wallet/category icon selector style.
class PlotIcon extends StatelessWidget {
  const PlotIcon({
    super.key,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: active
              ? themeData.colorScheme.primaryContainer
              : themeData.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(
            color: active
                ? themeData.colorScheme.primary
                : themeData.colorScheme.outline,
            width: active ? 2 : 1,
          ),
        ),
        child: Icon(
          iconFrom(icon),
          size: 22,
          color: active
              ? themeData.colorScheme.primary
              : themeData.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Default colors that can be used by wallets and categories.
///
/// Users are not limited to this list; [Color Selector] provides a selector
/// custom colors with slider and HEX code.
const List<int> colorAvailable = [
  0xFF1E6B4E,
  0xFF2A8462,
  0xFF4C7A6E,
  0xFF2F8F83,
  0xFF1F7A8C,
  0xFF3C6E9B,
  0xFF2F5DA8,
  0xFF3F51B5,
  0xFF6A4FB8,
  0xFF8B5CB8,
  0xFFA04A9E,
  0xFFC2456F,
  0xFFA93B32,
  0xFFB4553C,
  0xFFC2853A,
  0xFFD19B2E,
  0xFF7A6A4F,
  0xFF5C6A62,
  0xFF4A4F55,
  0xFF11181C,
];

/// Series of colored circles with checkmarks on active options, plus
/// one button for custom color.
class SelectorColor extends StatelessWidget {
  const SelectorColor({
    super.key,
    required this.active,
    required this.onSelect,
    this.list = colorAvailable,
  });

  final int active;
  final ValueChanged<int> onSelect;
  final List<int> list;

  Future<void> _openCustom(BuildContext context) async {
    final chosen = await showDialog<Color>(
      context: context,
      builder: (_) => _DialogColor(start: Color(active)),
    );
    if (chosen != null) onSelect(chosen.toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final custom = list.contains(active) ? null : active;

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // The special color that is being used remains at the forefront so that
        // visible as an active option, not missing from the list.
        if (custom != null) _Circle(active: true, color: custom),
        for (final color in list)
          _Circle(
            active: color == active,
            color: color,
            onTap: () => onSelect(color),
          ),
        Semantics(
          button: true,
          label: 'Warna khusus',
          child: Tooltip(
            message: 'Warna khusus',
            child: InkWell(
              onTap: () => _openCustom(context),
              customBorder: const CircleBorder(),
              child: Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      Color(0xFFFF0000),
                      Color(0xFFFFFF00),
                      Color(0xFF00FF00),
                      Color(0xFF00FFFF),
                      Color(0xFF0000FF),
                      Color(0xFFFF00FF),
                      Color(0xFFFF0000),
                    ],
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: themeData.colorScheme.surfaceContainer,
                  ),
                  child: Icon(
                    Icons.colorize,
                    size: 15,
                    color: themeData.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One color circle; can be tapped if [onTap] is given.
class _Circle extends StatelessWidget {
  const _Circle({required this.active, required this.color, this.onTap});

  final bool active;
  final int color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Color(color),
          shape: BoxShape.circle,
          border: Border.all(
            color: active
                ? themeData.colorScheme.onSurface
                : themeData.colorScheme.outline,
            width: active ? 2 : 1,
          ),
        ),
        child: active
            ? const Icon(Icons.check, size: 18, color: Colors.white)
            : null,
      ),
    );
  }
}

/// Custom color dialog: hue/saturation/brightness sliders plus HEX codes
/// can be typed for colors that must be accurate.
class _DialogColor extends StatefulWidget {
  const _DialogColor({required this.start});

  final Color start;

  @override
  State<_DialogColor> createState() => _DialogColorState();
}

class _DialogColorState extends State<_DialogColor> {
  late HSVColor _hsv;
  late final TextEditingController _hex;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.start);
    _hex = TextEditingController(text: hexColor(_hsv.toColor().toARGB32()));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _editHsv(HSVColor fresh) {
    setState(() => _hsv = fresh);
    final text = hexColor(fresh.toColor().toARGB32());
    if (_hex.text.toUpperCase() != text) {
      _hex.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _editHex(String text) {
    final clean = text.replaceAll('#', '').trim();
    if (clean.length != 6) return;
    final value = int.tryParse(clean, radix: 16);
    if (value == null) return;
    setState(() => _hsv = HSVColor.fromColor(Color(0xFF000000 | value)));
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = _hsv.toColor();

    return AlertDialog(
      title: const Text('Warna khusus'),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 64,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(Radii.control),
                  border: Border.all(color: themeData.colorScheme.outline),
                ),
                alignment: Alignment.center,
                child: Text(
                  hexColor(color.toARGB32()),
                  style: themeData.textTheme.titleMedium?.copyWith(
                    color:
                        ThemeData.estimateBrightnessForColor(color) ==
                            Brightness.dark
                        ? Colors.white
                        : Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextField(
                controller: _hex,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: const InputDecoration(
                  labelText: 'Kode HEX',
                  hintText: '#1E6B4E',
                ),
                onChanged: _editHex,
              ),
              const SizedBox(height: Spacing.md),
              _RowSlider(
                label: 'Rona',
                value: _hsv.hue,
                max: 360,
                colorActive: HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
                onEdit: (v) => _editHsv(_hsv.withHue(v)),
              ),
              _RowSlider(
                label: 'Saturasi',
                value: _hsv.saturation,
                max: 1,
                colorActive: color,
                onEdit: (v) => _editHsv(_hsv.withSaturation(v)),
              ),
              _RowSlider(
                label: 'Kecerahan',
                value: _hsv.value,
                max: 1,
                colorActive: color,
                onEdit: (v) => _editHsv(_hsv.withValue(v)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, color),
          child: const Text('Pakai'),
        ),
      ],
    );
  }
}

class _RowSlider extends StatelessWidget {
  const _RowSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.colorActive,
    required this.onEdit,
  });

  final String label;
  final double value;
  final double max;
  final Color colorActive;
  final ValueChanged<double> onEdit;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: themeData.textTheme.labelMedium),
              ),
              Text(
                max == 360 ? '${value.round()}°' : '${(value * 100).round()}%',
                style: themeData.textTheme.labelSmall,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 8,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            ),
            child: Slider(
              value: value,
              max: max,
              activeColor: colorActive,
              inactiveColor: themeData.colorScheme.surfaceContainerHigh,
              onChanged: onEdit,
            ),
          ),
        ],
      ),
    );
  }
}

/// Foldable filling part.
///
/// Used for icon and color selector: when closed only one line is visible
/// visible, so the form sheet doesn't immediately fill the screen.
class PartFold extends StatelessWidget {
  const PartFold({
    super.key,
    required this.title,
    required this.preview,
    required this.open,
    required this.onToggle,
    required this.child,
    this.summary,
  });

  final String title;

  /// A snapshot of the current selection, displayed on the left side of the title.
  final Widget preview;

  /// Small text below the title, for example the active color code.
  final String? summary;

  final bool open;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final corner = BorderRadius.circular(Radii.control);

    return Container(
      decoration: BoxDecoration(
        color: themeData.colorScheme.surfaceContainer,
        borderRadius: corner,
        border: Border.all(color: themeData.colorScheme.outline),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: corner,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.sm,
              ),
              child: Row(
                children: [
                  preview,
                  const SizedBox(width: Spacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: themeData.textTheme.bodyLarge),
                        if (summary != null)
                          Text(
                            summary!,
                            style: themeData.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: motionDuration(context, Motion.standard),
                    curve: Curves.easeOut,
                    child: Icon(
                      Icons.expand_more,
                      color: themeData.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: motionDuration(context, Motion.standard),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Spacing.md,
                      0,
                      Spacing.md,
                      Spacing.md,
                    ),
                    child: Column(
                      children: [
                        Divider(
                          color: themeData.colorScheme.outline,
                          height: 1,
                        ),
                        const SizedBox(height: Spacing.md),
                        child,
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Navigation bar notch that follows the size **and** position of the add button.
///
/// The default `CircularNotchedRectangle` always puts the curve right on the edge
/// top of the bar and use the guest width as is, so that the button
/// enlarged or lowered no longer followed by curves. This is the center
/// the arch is placed at `host.top + turun` with radius [radius] +
/// [margin], so the bow always sits neatly around the button.
class ButtonNotch extends NotchedShape {
  const ButtonNotch({
    required this.radius,
    required this.down,
    this.margin = 8,
    this.cornerTop = 28,
  });

  /// Add button radius.
  final double radius;

  /// The distance of the button center from the top edge of the bar. Positive means the button is down.
  final double down;

  /// Clear space between the edge of the button and the edge of the notch.
  final double margin;

  /// Rounded corners on the top two edges of the blade.
  final double cornerTop;

  @override
  Path getOuterPath(Rect host, Rect? guest) {
    final path = Path();
    final r = radius + margin;
    final cx = guest?.center.dx ?? host.center.dx;

    // The point of intersection of the arc with the top edge of the blade. When the button is lowered
    // as far as `turun`, the notch opening is narrowed as it should be.
    final t = down.clamp(0.0, r - 0.5);
    final opening = math.sqrt((r * r) - (t * t));

    path
      ..moveTo(host.left, host.top + cornerTop)
      ..quadraticBezierTo(host.left, host.top, host.left + cornerTop, host.top)
      ..lineTo(cx - opening, host.top)
      // Counterclockwise: the arc passes through the **bottom** of the circle,
      // so the blade forms a depression under the button.
      ..arcToPoint(
        Offset(cx + opening, host.top),
        radius: Radius.circular(r),
        clockwise: false,
        largeArc: true,
      )
      ..lineTo(host.right - cornerTop, host.top)
      ..quadraticBezierTo(
        host.right,
        host.top,
        host.right,
        host.top + cornerTop,
      )
      ..lineTo(host.right, host.bottom)
      ..lineTo(host.left, host.bottom)
      ..close();

    return path;
  }
}

/// Limits the width of content on wide screens.
///
/// On a regular cellphone, this widget has no effect. On tablets and foldable screens, content
/// stops expanding at [max] and is centered, so the text line is not
/// stretches across 1000dp and the buttons are not far apart.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.max = 640});

  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: max),
        child: child,
      ),
    );
  }
}

/// Subtle fade-and-rise entrance used for lists and cards.
///
/// Motion is short (220ms plus a tiny stagger capped by [Motion.staggerMaxItem])
/// and respects the system "remove animations" accessibility setting.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return child;
    final capped = index.clamp(0, Motion.staggerMaxItem);
    final duration =
        Motion.standard +
        Duration(milliseconds: Motion.stagger.inMilliseconds * capped);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Progress bar that eases to a new value instead of jumping.
class SmoothProgressBar extends StatelessWidget {
  const SmoothProgressBar({
    super.key,
    required this.value,
    this.minHeight = 6,
    this.color,
    this.backgroundColor,
  });

  final double value;
  final double minHeight;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(Radii.small),
      child: LinearProgressIndicator(
        value: clamped,
        minHeight: minHeight,
        color: color,
        backgroundColor: backgroundColor,
      ),
    );
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return bar;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: clamped),
      duration: Motion.number,
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => ClipRRect(
        borderRadius: BorderRadius.circular(Radii.small),
        child: LinearProgressIndicator(
          value: animated,
          minHeight: minHeight,
          color: color,
          backgroundColor: backgroundColor,
        ),
      ),
    );
  }
}

/// Wraps a row of a list so it can be shifted left to delete.
///
/// Deletion never happens directly on swipe: [confirm]
/// displays the dialog first, and only if the user agrees [delete]
/// executed. When cancelled, the row returns to its place.
class SwipeDelete extends StatelessWidget {
  const SwipeDelete({
    super.key,
    required this.itemKey,
    required this.confirm,
    required this.delete,
    required this.child,
  });

  final Key itemKey;
  final Future<bool> Function() confirm;
  final Future<void> Function() delete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Dismissible(
      key: itemKey,
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        if (!await confirm()) return false;
        await delete();
        return true;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        decoration: BoxDecoration(
          color: themeData.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(Radii.sheet),
        ),
        child: Icon(
          Icons.delete_outline,
          color: themeData.colorScheme.onErrorContainer,
        ),
      ),
      child: child,
    );
  }
}
