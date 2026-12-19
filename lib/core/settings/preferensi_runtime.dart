import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/notifications/notification_service.dart';
import '../../services/widget_bridge/home_widget_service.dart';
import '../debug/log_debug.dart';
import '../providers.dart';
import '../stream_providers.dart';

/// Menerjemahkan nilai tersimpan menjadi mode tema.
ThemeMode temaModeDari(String nilai) => switch (nilai) {
  'terang' => ThemeMode.light,
  'gelap' => ThemeMode.dark,
  _ => ThemeMode.system,
};

/// Menerapkan tema yang tersimpan ke lapisan tampilan.
///
/// Dipakai saat aplikasi dibuka dan sesudah pemulihan cadangan. Sebelumnya
/// preferensi hanya dibaca ketika halaman Pengaturan dibuka, sehingga aplikasi
/// sempat tampil dengan tema sistem walau pengguna memilih gelap atau terang.
Future<void> muatPreferensiTersimpan(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);
  final mode = temaModeDari(await repo.tema());
  ref.read(temaProvider.notifier).state = mode;
  ref.read(sertakanTargetTotalProvider.notifier).state = await repo
      .sertakanTargetDiTotal();
}

/// Menyusun ulang seluruh pengingat dari preferensi yang tersimpan.
///
/// Perlu dijalankan sesudah pemulihan karena jadwal notifikasi hidup di sistem,
/// bukan di database yang baru saja diganti.
Future<void> susunUlangPengingat(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);
  final daftar = await repo.pengingatDaftar();
  final layanan = NotificationService();
  await layanan.jadwalkanDaftar(daftar);

  // Ringkasan saldo ikut disusun ulang: jadwalnya hidup di sistem, bukan di
  // database yang baru saja diganti.
  if (await repo.ringkasanMalamAktif()) {
    final komponen = await bacaKomponenSaldo(ref);
    final waktu = await repo.ringkasanMalamWaktu();
    await layanan.jadwalkanRingkasanMalam(
      jam: waktu.jam,
      menit: waktu.menit,
      saldo: komponen,
    );
  } else {
    await layanan.batalkanRingkasanMalam();
  }
}

/// Menyalin sakelar yang dibaca sisi Android ke tempat yang benar.
///
/// Dua preferensi hidup di dua tempat sekaligus: nilai yang dicadangkan ada di
/// database, sedangkan pemakainya di sisi Android — `NotifikasiBankService`
/// membaca penyimpanan widget, dan mode debugging dibaca dari berkas penanda
/// sebelum database terbuka. Fungsi ini yang menjembatani keduanya.
///
/// Dipanggil setelah pemulihan supaya konfigurasi dari cadangan langsung
/// berlaku, dan saat halaman Pengaturan dibuka untuk merapikan selisih —
/// termasuk pemasangan yang sudah menyalakan sakelarnya sebelum nilainya mulai
/// disimpan di database (nilai itulah yang diadopsi, bukan ditimpa mati).
Future<void> terapkanSakelarAndroid(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);

  final bankTersimpan = await repo.bacaBankTersimpan();
  final bank = bankTersimpan ?? await HomeWidgetService.bacaBankAktif();
  if (bankTersimpan == null) await repo.setBacaBankAktif(bank);
  await HomeWidgetService.setBacaBank(bank);

  final debugTersimpan = await repo.debugTersimpan();
  final debug = debugTersimpan ?? LogDebug.instance.aktif;
  if (debugTersimpan == null) await repo.setDebugAktif(debug);
  if (debug != LogDebug.instance.aktif) {
    await LogDebug.instance.setAktif(debug);
  }
  await HomeWidgetService.setDebugAktif(debug);
}

/// Menerapkan semua preferensi yang bisa berubah saat aplikasi berjalan.
Future<void> terapkanPreferensiTersimpan(WidgetRef ref) async {
  await muatPreferensiTersimpan(ref);
  await susunUlangPengingat(ref);
  await terapkanSakelarAndroid(ref);
}
