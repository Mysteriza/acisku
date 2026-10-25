import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_theme.dart';
import 'features/settings/presentation/ai_settings_page.dart';

/// Kerangka aplikasi.
///
/// Untuk sementara beranda menuju Pengaturan Asisten AI, satu-satunya layar
/// yang sudah selesai. Router lengkap dipasang pada task berikutnya.
class AciskuApp extends StatelessWidget {
  const AciskuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Acisku',
      debugShowCheckedModeBanner: false,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      home: const AiSettingsPage(),
    );
  }
}
