import 'package:material_ui/material_ui.dart';

/// Number tokens for layout and motion, following `DESIGN.md`.
abstract final class Spacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Minimum safe distance for touch targets.
  static const double targetTouch = 48;
}

abstract final class Radii {
  static const double small = 8;
  static const double control = 12;
  static const double card = 16;
  static const double sheet = 20;
  static const double buttonCenter = 28;
}

/// Geometry of add button in navigation bar.
///
/// Shared by the navigation bar, the notch, and pages that have columns
/// input sticks to bottom — so no content is covered by buttons.
abstract final class AddButton {
  static const double diameter = 68;

  /// The distance of the center of the button from the top edge of the bar; positive means down.
  static const double down = 10;

  /// Clear space between the edge of the button and the edge of the notch.
  static const double marginNotch = 8;

  /// The space that must be left for the content so that it is not covered by the button.
  ///
  /// Calculating from the worst case: the button is right on the top edge of the bar
  /// navigation (no drop distance), plus safety distance. That way content
  /// remains safe even if the button position is rearranged.
  static const double spaceContent = diameter / 2 + Spacing.sm;
}

abstract final class Motion {
  static const Duration press = Duration(milliseconds: 90);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration chip = Duration(milliseconds: 180);
  static const Duration page = Duration(milliseconds: 300);
  static const Duration sheet = Duration(milliseconds: 260);
  static const Duration number = Duration(milliseconds: 400);
  static const Duration stagger = Duration(milliseconds: 30);

  /// Animated item borders when the list first appears.
  static const int staggerMaxItem = 8;
}

/// Returns [duration] unless the system asks to reduce or disable motion.
Duration motionDuration(BuildContext context, Duration duration) {
  if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
    return Duration.zero;
  }
  return duration;
}
