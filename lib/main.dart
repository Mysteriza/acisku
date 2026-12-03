import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/debug/log_debug.dart';
import 'core/format/tanggal.dart';
import 'services/notifications/notification_service.dart';
import 'services/widget_bridge/home_widget_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mode debugging dibaca paling awal supaya galat saat pembukaan aplikasi
  // ikut tercatat, bukan hanya kejadian setelah database terbuka.
  final log = LogDebug.instance;
  await log.muat();
  _pasangPenangkapGalat(log);
  log.info('Aplikasi dibuka.');

  // Tidak ditunggu: layar kunci harus tampil pada frame pertama. Formatter
  // tanggal Indonesia hanya dipakai setelah layar terbuka.
  unawaited(initializeDateFormatting(kLocaleId));

  // Pengingat yang diketuk harus mendarat di formulir catat, bukan Beranda.
  // Detail peluncuran hanya dilaporkan sekali, jadi dibaca sebelum layar
  // pertama; init ini belum memuat data zona waktu. Kegagalan di sini tidak
  // boleh menahan aplikasi dibuka.
  try {
    await NotificationService().siapkan();
  } on Object catch (galat, jejak) {
    log.galat('Notifikasi gagal disiapkan', galat, jejak);
  }

  runApp(const ProviderScope(child: AciskuApp()));

  // Widget layar utama hanya perlu disiapkan setelah frame pertama tampil,
  // supaya tidak ada panggilan platform yang menahan pembukaan aplikasi.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(HomeWidgetService.siapkan());
  });
}

/// Meneruskan galat yang tidak tertangani ke `debug.log`.
///
/// Perilaku bawaan Flutter (cetak ke konsol) tetap berjalan lewat
/// [galatBawaan], jadi tidak ada informasi yang hilang saat mode debugging
/// mati.
void _pasangPenangkapGalat(LogDebug log) {
  final galatBawaan = FlutterError.onError;

  FlutterError.onError = (detail) {
    log.galat(
      'Galat kerangka: ${detail.library}',
      detail.exception,
      detail.stack,
    );
    galatBawaan?.call(detail);
  };

  PlatformDispatcher.instance.onError = (kesalahan, jejak) {
    log.galat('Galat tak tertangani', kesalahan, jejak);
    return false;
  };
}
