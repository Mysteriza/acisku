import 'package:material_ui/material_ui.dart';

import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/theme/metrics.dart';

/// One card in the balance series: grand total or one wallet.
class BalanceCardData {
  const BalanceCardData({
    required this.title,
    required this.amount,
    required this.color,
    required this.icon,
    this.id,
    this.onTap,
    this.description,
    this.detailLeft,
    this.detailRight,
    this.highlightDetail = false,
  });

  /// Wallet ID. The Total Balance card does not have an ID because it is not a wallet.
  final String? id;

  /// Tap a wallet card to change it. `null` means display only card.
  final VoidCallback? onTap;

  final String title;
  final int amount;
  final Color color;
  final String icon;
  final String? description;

  /// Two small numbers at the foot of the card. Both use the same wide slot,
  /// so long numbers shorten with ellipsis instead of overlapping each other.
  final String? detailLeft;
  final String? detailRight;

  /// Display both details as prominent badges instead of small text.
  ///
  /// Total Balance card used: today's income and expenses are
  /// numbers that you want to read quickly, so they shouldn't just accompany your feet
  /// cards with lowercase letters.
  final bool highlightDetail;
}

/// Horizontal row of balance cards.
///
/// The first card is the Total Balance, followed by each wallet in order. Slide
/// left or right to switch cards; dots below indicate position
/// and can be tapped. The horizontal direction was deliberately chosen so that gestures do not scramble
/// with vertical scroll of the page.
class BalanceCarousel extends StatefulWidget {
  const BalanceCarousel({
    super.key,
    required this.card,
    required this.hidden,
    required this.onToggleHide,
    this.heightCard = 178,
  });

  final List<BalanceCardData> card;
  final bool hidden;
  final VoidCallback onToggleHide;
  final double heightCard;

  @override
  State<BalanceCarousel> createState() => _StackBalanceState();
}

class _StackBalanceState extends State<BalanceCarousel> {
  /// Space under the card so that the shadow is not cut off.
  static const double _spaceShadow = 22;

  late final PageController _control = PageController(viewportFraction: 0.92);
  int _page = 0;

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BalanceCarousel previous) {
    super.didUpdateWidget(previous);
    // Wallets can be added, deleted, or archived while Home is open.
    final amount = widget.card.length;
    if (amount > 0 && _page >= amount) {
      _page = amount - 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _control.hasClients) _control.jumpToPage(_page);
      });
    }
  }

  void _toPage(int page) {
    if (page == _page) return;
    _control.animateToPage(
      page,
      duration: Motion.standard,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final amount = widget.card.length;
    if (amount == 0) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          // Fixed card height; the bottom space is just for shadows.
          height: widget.heightCard + _spaceShadow,
          child: PageView.builder(
            controller: _control,
            itemCount: amount,
            padEnds: false,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, i) => RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.only(
                  right: Spacing.sm,
                  bottom: _spaceShadow,
                ),
                child: _CardFront(
                  content: widget.card[i],
                  hidden: widget.hidden,
                  onToggleHide: widget.onToggleHide,
                ),
              ),
            ),
          ),
        ),
        if (amount > 1) ...[
          const SizedBox(height: Spacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < amount; i++)
                Semantics(
                  button: true,
                  selected: i == _page,
                  label: 'Kartu ${i + 1} dari $amount',
                  child: InkResponse(
                    key: ValueKey('titik-kartu-$i'),
                    onTap: () => _toPage(i),
                    radius: 22,
                    // The touch area is enlarged even though the stem is small, so that
                    // the dot can be tapped without having to hit the target.
                    child: SizedBox(
                      width: 44,
                      height: 36,
                      child: Center(
                        child: AnimatedContainer(
                          duration: Motion.standard,
                          width: i == _page ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? themeData.colorScheme.primary
                                : themeData.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Front card: title, large amount, and small details at the foot of the card.
class _CardFront extends StatelessWidget {
  const _CardFront({
    required this.content,
    required this.hidden,
    required this.onToggleHide,
  });

  final BalanceCardData content;
  final bool hidden;
  final VoidCallback onToggleHide;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final top = _colorText(content.color);
    final dim = top.withValues(alpha: 0.74);

    return GestureDetector(
      // The wallet card can be tapped to change it. Button inside
      // (eyes, Transfer) still wins because it has its own gestures.
      onTap: content.onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.md,
          Spacing.lg,
          Spacing.md,
        ),
        decoration: BoxDecoration(
          color: content.color,
          borderRadius: BorderRadius.circular(Radii.sheet),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, limit) {
            // The horizontal card (height ±132) does not have room for all the rows.
            // The captions are removed first to create an In/Out badge
            // remains intact — it's the number most sought after on the Total Balance card.
            final concise = limit.maxHeight < 150;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: top.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(iconFrom(content.icon), size: 15, color: top),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: Text(
                        content.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: themeData.textTheme.titleSmall?.copyWith(
                          color: top,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onToggleHide,
                      visualDensity: VisualDensity.compact,
                      tooltip: hidden
                          ? 'Tampilkan nominal'
                          : 'Sembunyikan nominal',
                      icon: Icon(
                        hidden ? Icons.visibility_off : Icons.visibility,
                        size: 20,
                        color: dim,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.xs),
                _amount(context, themeData, top),
                if (content.description != null && !concise)
                  Text(
                    content.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: themeData.textTheme.bodySmall?.copyWith(color: dim),
                  ),
                const Spacer(),
                Row(
                  children: [
                    // Both details share the same width and shorten with
                    // ellipsis, so long numbers don't overlap each other.
                    Expanded(
                      child: Row(
                        children: [
                          if (content.detailLeft != null)
                            Flexible(
                              child: _Detail(
                                text: content.detailLeft!,
                                color: content.highlightDetail
                                    ? _colorDirection(
                                        top,
                                        _DirectionDetail.inflow,
                                      )
                                    : dim,
                                highlight: content.highlightDetail,
                                concise: concise,
                                direction: _DirectionDetail.inflow,
                              ),
                            ),
                          if (content.detailLeft != null &&
                              content.detailRight != null)
                            const SizedBox(width: Spacing.sm),
                          if (content.detailRight != null)
                            Flexible(
                              child: _Detail(
                                text: content.detailRight!,
                                color: content.highlightDetail
                                    ? _colorDirection(
                                        top,
                                        _DirectionDetail.outflow,
                                      )
                                    : dim,
                                highlight: content.highlightDetail,
                                concise: concise,
                                direction: _DirectionDetail.outflow,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (content.onTap != null) ...[
                      const SizedBox(width: Spacing.sm),
                      Text(
                        'Ubah',
                        style: themeData.textTheme.labelSmall?.copyWith(
                          color: dim,
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 14, color: dim),
                    ],
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Large card nominal.
  ///
  /// When an up card replaces a face card, the face value flies off the spot
  /// the small number in the upper right corner goes to its original place on the left while
  /// grow. The start and end points are calculated from the actual text size, so
  /// the start of the animation exactly overlaps the small numbers on the card at the back — no
  /// there are two numbers that seem to be fighting for space — and the right edge of the text isn't
  /// never dropped out of the card in the middle of the trip.
  Widget _amount(BuildContext context, ThemeData themeData, Color top) {
    final visible = formatRupiah(content.amount);
    const masked = 'Rp••••••';
    final style = themeData.textTheme.displaySmall?.copyWith(color: top);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Semantics(
        label: hidden ? 'Nominal disembunyikan' : visible,
        excludeSemantics: true,
        child: _MaskedText(
          visible: visible,
          masked: masked,
          hidden: hidden,
          style: style,
        ),
      ),
    );
  }
}

/// Cards peeking out at the back: only the top row is visible.
enum _DirectionDetail { inflow, outflow }

class _Detail extends StatelessWidget {
  const _Detail({
    required this.text,
    required this.color,
    this.highlight = false,
    this.concise = false,
    this.direction = _DirectionDetail.inflow,
  });

  final String text;
  final Color color;

  /// `true` draws a background badge instead of the usual small text.
  final bool highlight;

  /// Short card (horizontal mode): the words "In"/"Out" are discarded because
  /// the arrow icon already shows the direction, and without it the nominal value
  /// truncated ellipsis.
  final bool concise;
  final _DirectionDetail direction;

  String get _textVisible {
    if (!concise) return text;
    final space = text.indexOf(' ');
    return space > 0 ? text.substring(space + 1) : text;
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    if (!highlight) {
      return Text(
        _textVisible,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: themeData.textTheme.labelSmall?.copyWith(color: color),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(Radii.small),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            direction == _DirectionDetail.inflow
                ? Icons.south_west
                : Icons.north_east,
            size: 13,
            color: color,
          ),
          const SizedBox(width: Spacing.xs),
          Flexible(
            // Numbers shrink themselves when the digits are long. Previous text
            // cut off the ellipsis, so that a nominal amount such as Rp. 1,250,000 appears
            // as "Rp. 1,250..." — the money figure cannot appear half.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _textVisible,
                maxLines: 1,
                style: themeData.textTheme.labelMedium?.copyWith(
                  // Badge text is raised one step and bolded: numbers
                  // in/out should read as main numbers, right?
                  // additional information.
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders either [visible] or [masked] inside one fixed layout box.
///
/// Both texts stay in the Stack and only their opacity changes. That keeps the
/// width, font scale and left position of "Rp" identical when the eye button
/// is toggled, instead of letting FittedBox re-scale or re-center the text.
class _MaskedText extends StatelessWidget {
  const _MaskedText({
    required this.visible,
    required this.masked,
    required this.hidden,
    required this.style,
  });

  final String visible;
  final String masked;
  final bool hidden;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, Motion.standard);
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        AnimatedOpacity(
          opacity: hidden ? 0 : 1,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: Text(visible, maxLines: 1, style: style),
        ),
        AnimatedOpacity(
          opacity: hidden ? 1 : 0,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: Text(masked, maxLines: 1, style: style),
        ),
      ],
    );
  }
}

/// The color of the text contrasts with the color of the wallet card.
Color _colorText(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : const Color(0xFF16211C);

/// The Enter (green) and Exit (red) badge colors remain contrasting.
///
/// The Total Balance card has a dark green background, so the solid green will be drowned out
/// above; on the bright card it's the other way around. Shades are selected according to brightness
/// card, not a fixed color, so that both badges always read **and**
/// can still be distinguished as two different directions.
Color _colorDirection(Color topCard, _DirectionDetail direction) {
  final cardDark = topCard.computeLuminance() > 0.5;
  if (direction == _DirectionDetail.inflow) {
    return cardDark ? const Color(0xFF9BE7BF) : const Color(0xFF1E6B4E);
  }
  return cardDark ? const Color(0xFFFFB4A6) : const Color(0xFFA93B32);
}
