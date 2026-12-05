import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/format/format.dart';
import '../../core/settings/pengingat.dart';

/// Saldo satu dompet untuk badan notifikasi ringkasan.
typedef SaldoRingkasan = ({String nama, int saldo});

/// Teks ringkasan: satu baris per dompet, lalu totalnya.
String teksRingkasanSaldo(List<SaldoRingkasan> saldo) {
  final total = saldo.fold<int>(0, (jumlah, baris) => jumlah + baris.saldo);
  if (saldo.isEmpty) {
    return 'Belum ada dompet. Total: ${formatRupiah(total)}';
  }
  return [
    for (final baris in saldo) '${baris.nama}: ${formatRupiah(baris.saldo)}',
    'Total: ${formatRupiah(total)}',
  ].join('\n');
}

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

  /// Id tetap untuk ringkasan saldo malam; di luar rentang pengingat.
  static const int idRingkasanMalam = 900;
  static const String _kanalRingkasan = 'acisku_ringkasan';

  /// Payload notifikasi pengingat: ketukannya membuka formulir catat.
  static const String aksiTambah = 'tambah';

  /// Ketukan yang datang saat aplikasi sudah berjalan.
  static final StreamController<String> _ketukan =
      StreamController<String>.broadcast();

  /// Ketukan notifikasi yang belum dikerjakan.
  ///
  /// Disimpan di memori supaya ketukan tidak hilang saat aplikasi sempat
  /// terkunci: kerangka aplikasi dibuang ketika kunci, lalu dibentuk ulang
  /// setelah PIN benar dan membaca aksi yang sama.
  static String? _aksiTertunda;

  static Stream<String> get ketukan => _ketukan.stream;

  /// Aksi yang menunggu dikerjakan, atau `null` bila tidak ada.
  static String? aksiMenunggu() => _aksiTertunda;

  /// Menandai aksi sudah dikerjakan sehingga tidak diulang.
  static void selesaikanAksi() => _aksiTertunda = null;

  static String? _aksiDariPayload(String? payload) =>
      payload == aksiTambah ? aksiTambah : null;

  bool _siap = false;
  bool _zonaSiap = false;

  /// Menyiapkan plugin dan membaca ketukan yang membuka aplikasi.
  ///
  /// Dipanggil sejak `main()`: detail peluncuran hanya dilaporkan sekali, jadi
  /// harus dibaca sebelum layar pertama tampil. Data zona waktu belum disentuh
  /// di sini — itu baru dibutuhkan saat pengingat dijadwalkan.
  Future<void> siapkan() async {
    if (_siap) return;

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (respons) {
        final aksi = _aksiDariPayload(respons.payload);
        if (aksi == null) return;
        _aksiTertunda = aksi;
        _ketukan.add(aksi);
      },
    );

    try {
      final peluncuran = await _plugin.getNotificationAppLaunchDetails();
      if (peluncuran?.didNotificationLaunchApp ?? false) {
        final aksi = _aksiDariPayload(
          peluncuran?.notificationResponse?.payload,
        );
        if (aksi != null) _aksiTertunda = aksi;
      }
    } on Object {
      // Tanpa detail peluncuran aplikasi tetap jalan; paling jauh pengingat
      // yang diketuk hanya membuka Beranda seperti biasa.
    }

    _siap = true;
  }

  /// Data zona waktu hanya dibutuhkan saat menyusun jadwal, bukan saat aplikasi
  /// dibuka — memuatnya lebih awal menunda layar pertama tanpa manfaat.
  Future<void> _siapkanZona() async {
    if (_zonaSiap) return;

    tzdata.initializeTimeZones();
    // Zona waktu diambil dari perangkat. Dokumentasi `timezone` menyatakan
    // paket itu tidak bisa membaca zona perangkat sendiri dan menyarankan
    // `flutter_timezone`; mematok "Asia/Jakarta" membuat pengingat berbunyi
    // pada jam yang salah begitu pengguna berada di zona lain.
    tz.setLocalLocation(tz.getLocation(await _namaZonaPerangkat()));
    _zonaSiap = true;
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
    await _siapkanZona();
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
        // Ketukan pengingat mendarat di formulir catat, bukan Beranda.
        payload: aksiTambah,
      );
    }
  }

  /// Menjadwalkan ringkasan saldo pada jam yang dipilih pengguna.
  ///
  /// Isi notifikasi disusun saat penjadwalan, bukan saat berbunyi. Karena itu
  /// pemanggil wajib menjadwalkan ulang setiap kali saldo berubah atau halaman
  /// pengaturan dibuka; `widget_sync` melakukannya setelah setiap perubahan
  /// yang memengaruhi saldo.
  Future<void> jadwalkanRingkasanMalam({
    required int jam,
    required int menit,
    required List<SaldoRingkasan> saldo,
  }) async {
    await siapkan();
    await _siapkanZona();
    await _plugin.cancel(id: idRingkasanMalam);

    final sekarang = tz.TZDateTime.now(tz.local);
    var jadwal = tz.TZDateTime(
      tz.local,
      sekarang.year,
      sekarang.month,
      sekarang.day,
      jam,
      menit,
    );
    if (!jadwal.isAfter(sekarang)) {
      jadwal = jadwal.add(const Duration(days: 1));
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final mode = await android?.canScheduleExactNotifications() == true
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final badan = teksRingkasanSaldo(saldo);
    await _plugin.zonedSchedule(
      id: idRingkasanMalam,
      title: 'Ringkasan saldo',
      body: badan,
      scheduledDate: jadwal,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _kanalRingkasan,
          'Ringkasan saldo malam',
          channelDescription: 'Sisa saldo tiap dompet dan totalnya',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          // Saldo tidak ditampilkan di layar kunci: notifikasi ini memuat
          // data keuangan dan bisa dibaca orang lain yang memegang perangkat.
          visibility: NotificationVisibility.private,
          styleInformation: BigTextStyleInformation(
            badan,
            contentTitle: 'Ringkasan saldo',
            summaryText: 'Sisa saldo tiap dompet',
          ),
        ),
      ),
      androidScheduleMode: mode,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> batalkanRingkasanMalam() async {
    await siapkan();
    await _plugin.cancel(id: idRingkasanMalam);
  }

  Future<void> batalkan() async {
    await siapkan();
    for (var id = _idAwal; id <= _idAkhir; id++) {
      await _plugin.cancel(id: id);
    }
    await _plugin.cancel(id: idRingkasanMalam);
  }

  Future<int> jumlahTerjadwal() async {
    await siapkan();
    return (await _plugin.pendingNotificationRequests()).length;
  }
}
