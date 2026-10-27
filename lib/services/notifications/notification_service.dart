import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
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
    // Zona waktu diambil dari perangkat. Dokumentasi `timezone` menyatakan
    // paket itu tidak bisa membaca zona perangkat sendiri dan menyarankan
    // `flutter_timezone`; mematok "Asia/Jakarta" membuat pengingat berbunyi
    // pada jam yang salah begitu pengguna berada di zona lain.
    tz.setLocalLocation(tz.getLocation(await _namaZonaPerangkat()));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );
    _siap = true;
  }

  /// Nama zona waktu perangkat, mis. `Asia/Jakarta`.
  ///
  /// Bila platform tidak menjawab, jadwal memakai offset perangkat saat ini
  /// sebagai gantinya — bukan zona tetap — supaya jam pengingat tetap mengikuti
  /// pengguna, bukan pabrik.
  Future<String> _namaZonaPerangkat() async {
    try {
      final zona = await FlutterTimezone.getLocalTimezone();
      if (zona.identifier.isNotEmpty) return zona.identifier;
    } on Object {
      // Dibiarkan: cadangan di bawah tetap menghasilkan jadwal yang benar.
    }

    final offset = DateTime.now().timeZoneOffset;
    for (final nama in tz.timeZoneDatabase.locations.keys) {
      if (tz.getLocation(nama).currentTimeZone.offset == offset) return nama;
    }
    return 'UTC';
  }

  Future<bool> mintaIzin() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Meminta izin alarm presisi (Android 12+).
  ///
  /// Mengikuti alur resmi Android: periksa dengan `canScheduleExactAlarms()`,
  /// lalu buka layar "Alarm & pengingat" bila belum diizinkan. Mengembalikan
  /// `true` bila jadwal presisi boleh dipakai.
  Future<bool> mintaIzinPresisi() async {
    await siapkan();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    if (await canScheduleExact()) return true;
    final diberikan = await android.requestExactAlarmsPermission() ?? false;
    return diberikan || await canScheduleExact();
  }

  /// Apakah Android mengizinkan jadwal presisi saat ini.
  ///
  /// `false` berarti pengingat tetap dijadwalkan dengan mode tidak presisi
  /// (Android boleh menundanya sampai satu jam), jadi layar Pengingat memberi
  /// tahu pengguna dan menawarkan tombol untuk mengaktifkannya.
  Future<bool> canScheduleExact() async {
    await siapkan();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  /// Menyusun ulang seluruh pengingat: jadwal lama dibatalkan lebih dulu,
  /// lalu setiap pengingat aktif dijadwalkan harian pada jamnya sendiri.
  Future<void> jadwalkanDaftar(List<Pengingat> daftar) async {
    await siapkan();
    for (var id = _idAwal; id <= _idAkhir; id++) {
      await _plugin.cancel(id: id);
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    // Presisi bila diizinkan; kalau tidak, jadwal tetap dibuat dengan mode
    // tidak presisi supaya pengingat tidak hilang sama sekali.
    final mode = await android?.canScheduleExactNotifications() == true
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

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
        androidScheduleMode: mode,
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
