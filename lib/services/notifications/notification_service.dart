import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/settings/pengingat.dart';

/// Pengingat harian. Jumlahnya mengikuti daftar yang dibuat pengguna.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Id notifikasi pengingat memakai rentang tetap supaya mudah dibatalkan
  /// seluruhnya sebelum menyusun jadwal baru.
  static const int _idAwal = 1001;
  static const int _idAkhir = 1100;
  static const String _kanal = 'acisku_pengingat';

  bool _siap = false;

  Future<void> siapkan() async {
    if (_siap) return;

    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );
    _siap = true;
  }

  Future<bool> mintaIzin() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Menyusun ulang seluruh pengingat: jadwal lama dibatalkan lebih dulu,
  /// lalu setiap pengingat aktif dijadwalkan harian pada jamnya sendiri.
  Future<void> jadwalkanDaftar(List<Pengingat> daftar) async {
    await siapkan();
    for (var id = _idAwal; id <= _idAkhir; id++) {
      await _plugin.cancel(id: id);
    }

    final aktif = [
      for (final p in daftar)
        if (p.aktif) p,
    ]..sort((a, b) => a.menitHariIni.compareTo(b.menitHariIni));

    for (var i = 0; i < aktif.length && i < _idAkhir - _idAwal; i++) {
      final p = aktif[i];
      final sekarang = tz.TZDateTime.now(tz.local);
      var jadwal = tz.TZDateTime(
        tz.local,
        sekarang.year,
        sekarang.month,
        sekarang.day,
        p.jam,
        p.menit,
      );
      if (!jadwal.isAfter(sekarang)) {
        jadwal = jadwal.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id: _idAwal + i,
        title: 'Acisku',
        body: p.pesan.isEmpty ? 'Sudah catat pengeluaran hari ini?' : p.pesan,
        scheduledDate: jadwal,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _kanal,
            'Pengingat harian',
            channelDescription: 'Pengingat mencatat transaksi',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> batalkan() async {
    await siapkan();
    for (var id = _idAwal; id <= _idAkhir; id++) {
      await _plugin.cancel(id: id);
    }
  }

  Future<int> jumlahTerjadwal() async {
    await siapkan();
    return (await _plugin.pendingNotificationRequests()).length;
  }
}
