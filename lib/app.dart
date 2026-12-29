import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/debug/app_log.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/metrics.dart';
import 'features/onboarding/presentation/onboarding_gate.dart';

/// Application framework.
///
/// No splash: the first widget rendered is [OnboardingGate],
/// which immediately displays the lock screen when the PIN has been set.
class AciskuApp extends ConsumerWidget {
  const AciskuApp({super.key});

  /// One logger for the entire life of the application: [`Navigator`] install and
  /// releasing the observer every time `MaterialApp` is rebuilt if the object
  /// new, so that traces of the page can be lost.
  static final NavigatorObserver _logger = NavigationTracker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Acisku',
      debugShowCheckedModeBanner: false,
      navigatorKey: ref.watch(navigatorKeyProvider),
      navigatorObservers: [_logger],
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ref.watch(themeProvider),
      themeAnimationDuration: Motion.standard,
      themeAnimationCurve: Curves.easeOutCubic,
      home: const OnboardingGate(),
    );
  }
}
