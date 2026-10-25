import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'home_widget_service.dart';

/// Menyegarkan angka pada widget layar utama dari database.
///
/// Dipanggil saat aplikasi dibuka dan setelah setiap perubahan yang
/// memengaruhi saldo, supaya widget tidak pernah menampilkan angka basi.
Future<void> sinkronkanWidget(WidgetRef ref) async {
  final db = await ref.read(appDatabaseProvider.future);
  final ringkasan = await db.watchRingkasanHari(DateTime.now()).first;
  final saldo = await db.watchSaldoSemua().first;

  await HomeWidgetService.sinkronkan(
    totalSaldo: saldo.fold<int>(0, (jumlah, baris) => jumlah + baris.saldo),
    pengeluaranHariIni: ringkasan.keluar,
    pemasukanHariIni: ringkasan.masuk,
  );
}
