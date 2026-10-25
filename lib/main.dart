import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/format/tanggal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Formatter tanggal Indonesia butuh data locale dimuat lebih dulu.
  await initializeDateFormatting(kLocaleId);

  runApp(const ProviderScope(child: AciskuApp()));
}
