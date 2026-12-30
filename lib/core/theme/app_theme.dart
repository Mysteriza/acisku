import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'metrics.dart';

/// Acisku's bright theme.
ThemeData buildLightTheme() {
  const tinta = AciskuPalette.tinta;
  const tintaDim = AciskuPalette.tintaDim;

  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AciskuPalette.greenTua,
    onPrimary: Colors.white,
    primaryContainer: AciskuPalette.surfaceHeight,
    onPrimaryContainer: AciskuPalette.greenTua,
    secondary: AciskuPalette.green,
    onSecondary: Colors.white,
    secondaryContainer: AciskuPalette.surfaceHeight,
    onSecondaryContainer: tinta,
    error: AciskuPalette.danger,
    onError: Colors.white,
    surface: AciskuPalette.background,
    onSurface: tinta,
    surfaceContainerLowest: AciskuPalette.background,
    surfaceContainerLow: AciskuPalette.surface,
    surfaceContainer: AciskuPalette.surface,
    surfaceContainerHigh: AciskuPalette.surfaceHeight,
    surfaceContainerHighest: AciskuPalette.surfaceHeight,
    onSurfaceVariant: tintaDim,
    outline: AciskuPalette.line,
    outlineVariant: AciskuPalette.line,
  );

  return _base(
    scheme: scheme,
    tinta: tinta,
    tintaDim: tintaDim,
    background: AciskuPalette.background,
    surface: AciskuPalette.surface,
    line: AciskuPalette.line,
    accent: AciskuPalette.greenTua,
    onAccent: Colors.white,
  );
}

/// My Acis dark theme.
ThemeData buildDarkTheme() {
  const tinta = AciskuPalette.tintaDark;
  const tintaDim = AciskuPalette.tintaDimDark;

  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AciskuPalette.greenDark,
    onPrimary: AciskuPalette.backgroundDark,
    primaryContainer: AciskuPalette.surfaceHeightDark,
    onPrimaryContainer: tinta,
    secondary: AciskuPalette.greenDark,
    onSecondary: AciskuPalette.backgroundDark,
    secondaryContainer: AciskuPalette.surfaceHeightDark,
    onSecondaryContainer: tinta,
    error: AciskuPalette.tanahClayDark,
    onError: AciskuPalette.backgroundDark,
    surface: AciskuPalette.backgroundDark,
    onSurface: tinta,
    surfaceContainerLowest: AciskuPalette.backgroundDark,
    surfaceContainerLow: AciskuPalette.surfaceDark,
    surfaceContainer: AciskuPalette.surfaceDark,
    surfaceContainerHigh: AciskuPalette.surfaceHeightDark,
    surfaceContainerHighest: AciskuPalette.surfaceHeightDark,
    onSurfaceVariant: tintaDim,
    outline: AciskuPalette.lineDark,
    outlineVariant: AciskuPalette.lineDark,
  );

  return _base(
    scheme: scheme,
    tinta: tinta,
    tintaDim: tintaDim,
    background: AciskuPalette.backgroundDark,
    surface: AciskuPalette.surfaceDark,
    line: AciskuPalette.lineDark,
    accent: AciskuPalette.greenDark,
    onAccent: AciskuPalette.backgroundDark,
  );
}

ThemeData _base({
  required ColorScheme scheme,
  required Color tinta,
  required Color tintaDim,
  required Color background,
  required Color surface,
  required Color line,
  required Color accent,
  required Color onAccent,
}) {
  final cornerControl = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.control),
  );
  final textTheme = buildTextTheme(tinta: tinta, tintaDim: tintaDim);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    splashColor: tinta.withValues(alpha: 0.10),
    highlightColor: Colors.transparent,
    hoverColor: tinta.withValues(alpha: 0.04),
    textTheme: textTheme,
    listTileTheme: ListTileThemeData(
      titleTextStyle: textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: tinta,
      ),
      subtitleTextStyle: textTheme.bodySmall?.copyWith(color: tintaDim),
      leadingAndTrailingTextStyle: textTheme.bodySmall?.copyWith(
        color: tintaDim,
      ),
    ),
    // Depth is built from surface lines and colors, not shadows.
    cardTheme: CardThemeData(
      elevation: 0,
      color: surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: line),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      systemOverlayStyle: scheme.brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.headlineSmall,
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccent,
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
        textStyle: textTheme.labelLarge,
        shape: cornerControl,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: tinta,
        side: BorderSide(color: line),
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
        shape: cornerControl,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.md,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: accent, width: 2),
      ),
      hintStyle: TextStyle(color: tintaDim, fontFamily: kFontFamily),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: tinta,
      contentTextStyle: TextStyle(
        color: background,
        fontFamily: kFontFamily,
        fontSize: 14,
      ),
      shape: cornerControl,
    ),
    // The bottom sheet must have its own surface. Previously the background
    // transparent, so that the contents of the sheet appear to stack on top of the page on
    // behind him.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      modalBackgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: tinta.withValues(alpha: 0.42),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.sheet),
        ),
        side: BorderSide(color: line),
      ),
    ),
    // InkSparkle reads as a bright white flash on a dark surface,
    // So it was replaced by Ripple which uses the theme ink color.
    splashFactory: InkRipple.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: AciskuPageTransitionsBuilder(),
        TargetPlatform.iOS: AciskuPageTransitionsBuilder(),
        TargetPlatform.linux: AciskuPageTransitionsBuilder(),
        TargetPlatform.macOS: AciskuPageTransitionsBuilder(),
        TargetPlatform.windows: AciskuPageTransitionsBuilder(),
      },
    ),
  );
}

/// Short fade and slight rise for page transitions.
///
/// Flutter already schedules frames at the display refresh rate (60/120Hz);
/// this transition stays on opacity/transform so it is cheap on both. It
/// returns the child directly when the system disables animations.
class AciskuPageTransitionsBuilder extends PageTransitionsBuilder {
  const AciskuPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      return child;
    }
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Acisku color, copied exactly from `DESIGN.md`.
///
/// The values here have been tested for contrast. Changes one hex without counting
/// Resetting the contrast will damage readability.
abstract final class AciskuPalette {
  // Bright theme
  static const Color background = Color(0xFFFBF8F2);
  static const Color surface = Color(0xFFF5F0E6);
  static const Color surfaceHeight = Color(0xFFEDE6D8);
  static const Color line = Color(0xFFDED6C6);
  static const Color tinta = Color(0xFF121A16);
  static const Color tintaDim = Color(0xFF5C6A62);
  static const Color greenTua = Color(0xFF17513C);
  static const Color green = Color(0xFF1E6B4E);
  static const Color greenBright = Color(0xFF2A8462);
  static const Color tanahClay = Color(0xFFB4553C);
  static const Color danger = Color(0xFFA93B32);

  // Dark theme: neutral gray. Green is only used as a thin accent,
  // so that there are no neon nuances on a dark screen.
  static const Color backgroundDark = Color(0xFF121316);
  static const Color surfaceDark = Color(0xFF1A1C20);
  static const Color surfaceHeightDark = Color(0xFF23262B);
  static const Color lineDark = Color(0xFF2E3238);
  static const Color tintaDark = Color(0xFFE8E9EB);
  static const Color tintaDimDark = Color(0xFFA0A4AB);
  static const Color greenDark = Color(0xFF8FB59A);
  static const Color tanahClayDark = Color(0xFFE0A18F);
}

/// One font family for the entire application.
const String kFontFamily = 'PlusJakartaSans';

/// Typographic scale of `DESIGN.md`.
TextTheme buildTextTheme({required Color tinta, required Color tintaDim}) {
  TextStyle basic({
    required double size,
    required FontWeight berat,
    Color? color,
    double? heightRow,
    double? spaceLetters,
  }) {
    return TextStyle(
      fontFamily: kFontFamily,
      fontSize: size,
      fontWeight: berat,
      color: color ?? tinta,
      height: heightRow,
      letterSpacing: spaceLetters,
    );
  }

  return TextTheme(
    // Main balance on home card.
    displayLarge: basic(
      size: 34,
      berat: FontWeight.w700,
      heightRow: 1.15,
      spaceLetters: -0.6,
    ).tabular,
    // Amount in summary card and transaction line.
    titleLarge: basic(
      size: 22,
      berat: FontWeight.w700,
      spaceLetters: -0.3,
    ).tabular,
    // Screen title.
    headlineSmall: basic(size: 24, berat: FontWeight.w700, spaceLetters: -0.4),
    // Primary section title and dialog title.
    titleMedium: basic(size: 16, berat: FontWeight.w700, heightRow: 1.25),
    // Secondary group title (for example Dompet / Target tabungan groups).
    titleSmall: basic(size: 14, berat: FontWeight.w600, heightRow: 1.25),
    // Contents.
    bodyMedium: basic(size: 15, berat: FontWeight.w400, heightRow: 1.45),
    // Emphasized list title and empty-state title.
    bodyLarge: basic(size: 16, berat: FontWeight.w500, heightRow: 1.4),
    // Supporting descriptions.
    bodySmall: basic(
      size: 12,
      berat: FontWeight.w400,
      heightRow: 1.35,
      color: tintaDim,
    ),
    // Labels and descriptions.
    labelMedium: basic(size: 13, berat: FontWeight.w500, color: tintaDim),
    // Small captions and badges.
    labelSmall: basic(
      size: 12,
      berat: FontWeight.w600,
      heightRow: 1.2,
      color: tintaDim,
    ),
    // Button.
    labelLarge: basic(size: 15, berat: FontWeight.w600),
  );
}

extension TabularNums on TextStyle {
  /// Column average number. Used whenever the amount value is displayed.
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
