import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/debug/log_debug.dart';
import '../../core/providers.dart';
import 'home_widget_service.dart';

/// Batas waktu penyegaran widget.
///
/// Kanal platform bisa tidak pernah menjawab (plugin tidak terpasang, layar
/// utama tidak siap). Tanpa batas ini, pemanggil yang menunggunya ikut
/// menggantung: lembar dompet tidak pernah tertutup dan tombol Simpan terkunci
/// padahal datanya sudah tersimpan.
const Duration _batasSegarkan = Duration(seconds: 3);

/// Menyegarkan angka pada widget layar utama dari database.
///
/// Dipanggil saat aplikasi dibuka dan setelah setiap perubahan yang
/// memengaruhi saldo, supaya widget tidak pernah menampilkan angka basi.
///
/// **Kegagalan di sini tidak boleh menggagalkan penyimpanan.** Widget hanyalah
/// tampilan tambahan: datanya sudah tersimpan sebelum fungsi ini dipanggil, jadi
/// galat maupun kelambatan dilaporkan ke log dan tidak dilempar ke pemanggil.
Future<void> sinkronkanWidget(WidgetRef ref) async {
  try {
    await _segarkan(ref).timeout(_batasSegarkan);
  } on TimeoutException {
    LogDebug.instance.peringatan(
      'Widget gagal disegarkan: tidak menjawab dalam '
      '${_batasSegarkan.inSeconds} detik.',
    );
  } on Object catch (galat) {
    // Dicatat, bukan didiamkan: widget yang basi tetap perlu diketahui.
    LogDebug.instance.peringatan(
      'Widget gagal disegarkan: ${galat.runtimeType}',
    );
  }
}

Future<void> _segarkan(WidgetRef ref) async {
  final db = await ref.read(appDatabaseProvider.future);
  final ringkasan = await db.watchRingkasanHari(DateTime.now()).first;
  final saldo = await db.watchSaldoSemua().first;

  await HomeWidgetService.sinkronkan(
    totalSaldo: saldo.fold<int>(0, (jumlah, baris) => jumlah + baris.saldo),
    pengeluaranHariIni: ringkasan.keluar,
    pemasukanHariIni: ringkasan.masuk,
  );
}
