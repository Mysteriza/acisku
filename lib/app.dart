import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/debug/log_debug.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/presentation/onboarding_gate.dart';

/// Kerangka aplikasi.
///
/// Tidak ada splash: widget pertama yang dirender adalah [OnboardingGate],
/// yang langsung menampilkan layar kunci bila PIN sudah dipasang.
class AciskuApp extends ConsumerWidget {
  const AciskuApp({super.key});

  /// Satu pencatat untuk seluruh umur aplikasi: [`Navigator`] memasang dan
  /// melepas observer setiap kali `MaterialApp` dibangun ulang kalau objeknya
  /// baru, sehingga jejak halaman bisa hilang.
  static final NavigatorObserver _pencatat = PencatatNavigasi();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Acisku',
      debugShowCheckedModeBanner: false,
      navigatorKey: ref.watch(navigatorKeyProvider),
      navigatorObservers: [_pencatat],
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ref.watch(temaProvider),
      home: const OnboardingGate(),
    );
  }
}
