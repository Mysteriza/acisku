import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/notifications/notification_service.dart';
import '../providers.dart';

/// Menerjemahkan nilai tersimpan menjadi mode tema.
ThemeMode temaModeDari(String nilai) => switch (nilai) {
  'terang' => ThemeMode.light,
  'gelap' => ThemeMode.dark,
  _ => ThemeMode.system,
};

/// Menerapkan tema yang tersimpan ke lapisan tampilan.
///
/// Dipakai saat aplikasi dibuka dan sesudah pemulihan cadangan. Sebelumnya
/// tema hanya dibaca ketika halaman Pengaturan dibuka, sehingga aplikasi
/// sempat tampil dengan tema sistem walau pengguna memilih gelap atau terang.
Future<void> muatTemaTersimpan(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);
  final mode = temaModeDari(await repo.tema());
  ref.read(temaProvider.notifier).state = mode;
}

/// Menyusun ulang seluruh pengingat dari preferensi yang tersimpan.
///
/// Perlu dijalankan sesudah pemulihan karena jadwal notifikasi hidup di sistem,
/// bukan di database yang baru saja diganti.
Future<void> susunUlangPengingat(WidgetRef ref) async {
  final repo = await ref.read(settingsRepositoryProvider.future);
  final daftar = await repo.pengingatDaftar();
  await NotificationService().jadwalkanDaftar(daftar);
}

/// Menerapkan semua preferensi yang bisa berubah saat aplikasi berjalan.
Future<void> terapkanPreferensiTersimpan(WidgetRef ref) async {
  await muatTemaTersimpan(ref);
  await susunUlangPengingat(ref);
}
