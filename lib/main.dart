import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/format/tanggal.dart';
import 'services/widget_bridge/home_widget_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Tidak ditunggu: layar kunci harus tampil pada frame pertama. Formatter
  // tanggal Indonesia hanya dipakai setelah layar terbuka.
  unawaited(initializeDateFormatting(kLocaleId));

  // Menangani peluncuran dari tombol widget layar utama.
  unawaited(HomeWidgetService.siapkan());

  runApp(const ProviderScope(child: AciskuApp()));
}
