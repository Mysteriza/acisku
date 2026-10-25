import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Pengingat harian. Satu jadwal saja, sesuai keputusan produk.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const int _idPengingat = 1001;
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

  Future<void> jadwalkan({
    required int jam,
    required int menit,
    required String pesan,
  }) async {
    await siapkan();
    await _plugin.cancel(id: _idPengingat);

    final sekarang = tz.TZDateTime.now(tz.local);
    var jadwal = tz.TZDateTime(
      tz.local,
      sekarang.year,
      sekarang.month,
      sekarang.day,
      jam,
      menit,
    );
    if (jadwal.isBefore(sekarang)) {
      jadwal = jadwal.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _idPengingat,
      title: 'Acisku',
      body: pesan,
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

  Future<void> batalkan() async {
    await siapkan();
    await _plugin.cancel(id: _idPengingat);
  }

  Future<int> jumlahTerjadwal() async {
    await siapkan();
    return (await _plugin.pendingNotificationRequests()).length;
  }
}
