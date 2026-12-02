import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// Tingkat catatan debug. Hanya tiga tingkat: cukup untuk memisahkan arus
/// normal dari hal yang perlu diperiksa.
enum TingkatLog { info, peringatan, galat }

/// Pencatat kejadian aplikasi ke berkas `debug.log`.
///
/// Hanya menulis bila pengguna menyalakan **Mode debugging** di Pengaturan.
/// Saat mati, tidak ada berkas yang ditulis dan tidak ada biaya berarti: setiap
/// pemanggilan hanya memeriksa satu boolean.
///
/// Berkasnya sengaja kecil (dipotong otomatis di 256 KB) supaya tidak
/// menghabiskan penyimpanan perangkat walau dibiarkan menyala berhari-hari.
class LogDebug {
  LogDebug._();

  static final LogDebug instance = LogDebug._();

  static const String namaBerkas = 'debug.log';

  /// Penanda mode debugging. Berkas terpisah, bukan baris di `debug.log`,
  /// supaya "Hapus log" tidak ikut mematikan modenya.
  static const String namaPenanda = 'debug.aktif';

  static const int _batasByte = 256 * 1024;
  static const int _sisakanByte = 128 * 1024;

  bool _aktif = false;
  File? _berkas;
  Future<void> _antre = Future<void>.value();

  bool get aktif => _aktif;

  /// Membaca status mode debugging dari penyimpanan.
  ///
  /// Dipanggil sebelum aplikasi dijalankan supaya galat saat pembukaan dini
  /// ikut tercatat.
  Future<void> muat() async {
    try {
      final penanda = await _berkasPenanda();
      _aktif = await penanda.exists();
    } on Object {
      _aktif = false;
    }
  }

  Future<void> setAktif(bool nilai) async {
    _aktif = nilai;
    try {
      final penanda = await _berkasPenanda();
      if (nilai) {
        await penanda.writeAsString(
          '${DateTime.now().toIso8601String()}\n',
          flush: true,
        );
        catat(TingkatLog.info, 'Mode debugging dinyalakan.');
      } else if (await penanda.exists()) {
        await penanda.delete();
      }
    } on Object {
      // Penyimpanan tidak bisa ditulis: mode tetap dianggap mati.
      _aktif = false;
    }
  }

  /// Lokasi `debug.log`, atau `null` bila penyimpanan aplikasi tidak terbaca.
  Future<String?> lokasi() async {
    try {
      return (await _berkasLog()).path;
    } on Object {
      return null;
    }
  }

  void info(String pesan) => catat(TingkatLog.info, pesan);

  void peringatan(String pesan) => catat(TingkatLog.peringatan, pesan);

  void galat(String pesan, [Object? kesalahan, StackTrace? jejak]) {
    // Hanya **jenis** galat yang dicatat, tidak pesannya.
    //
    // Pesan galat bisa memuat nominal uang: `DanaTidakCukupFailure` menyebut
    // sisa dana, dan `SqliteException` dari pelanggaran `CHECK`/kunci asing
    // menyertakan seluruh parameter `INSERT` — termasuk nominal dan id.
    // `debug.log` adalah berkas biasa di penyimpanan aplikasi, bukan database
    // terenkripsi, dan isinya bisa disalin lewat layar Log debug. Aturan proyek
    // melarang nominal masuk ke sana, jadi detail teknis yang berharga tetap
    // diambil dari jenis galat dan jejak tumpukan, bukan dari pesannya.
    final tambahan = kesalahan == null ? '' : ' · ${kesalahan.runtimeType}';
    catat(TingkatLog.galat, '$pesan$tambahan');
    if (jejak != null) catat(TingkatLog.galat, jejak.toString().trimRight());
  }

  /// Baris log yang siap ditulis.
  ///
  /// Dipisah dari [catat] supaya aturan "tanpa nominal" bisa diuji tanpa
  /// menyentuh berkas: uji tidak perlu menyalakan mode debugging atau menulis
  /// apa pun ke penyimpanan perangkat.
  static String susunBaris({
    required TingkatLog tingkat,
    required String pesan,
    Object? kesalahan,
    DateTime? waktu,
  }) {
    final isi = kesalahan == null
        ? pesan
        : '$pesan · ${kesalahan.runtimeType}';
    return '${(waktu ?? DateTime.now()).toIso8601String()} '
        '[${tingkat.name.toUpperCase()}] '
        '${isi.replaceAll('\r', ' ⏎ ').replaceAll('\n', ' ⏎ ')}';
  }

  /// Menulis satu baris. Penulisan diantrekan supaya baris tidak bertumpuk
  /// saat beberapa kejadian terjadi pada waktu yang sama.
  void catat(TingkatLog tingkat, String pesan) {
    if (!_aktif) return;
    final baris = susunBaris(tingkat: tingkat, pesan: pesan);
    _antre = _antre.then((_) => _tulis(baris)).catchError((Object _) {});
  }

  Future<void> _tulis(String baris) async {
    try {
      final berkas = await _berkasLog();
      await _potongBilaBesar(berkas);
      await berkas.writeAsString(
        '$baris\n',
        flush: true,
        mode: FileMode.append,
      );
    } on Object {
      // Kegagalan menulis log tidak boleh mengganggu aplikasi.
    }
  }

  /// Isi `debug.log`, atau string kosong bila belum ada.
  Future<String> baca() async {
    try {
      final berkas = await _berkasLog();
      if (!await berkas.exists()) return '';
      return await berkas.readAsString();
    } on Object {
      return '';
    }
  }

  Future<void> kosongkan() async {
    try {
      final berkas = await _berkasLog();
      if (await berkas.exists()) await berkas.delete();
    } on Object {
      // Tidak ada yang perlu dilakukan: isi lama tetap ada.
    }
  }

  /// Memotong berkas yang melewati batas, menyisakan bagian terbaru.
  Future<void> _potongBilaBesar(File berkas) async {
    if (!await berkas.exists()) return;
    if (await berkas.length() <= _batasByte) return;

    final isi = await berkas.readAsString();
    final potong = isi.length > _sisakanByte
        ? isi.substring(isi.length - _sisakanByte)
        : isi;
    // Baris pertama hasil potongan hampir pasti terbelah; buang.
    final bersih = potong.contains('\n')
        ? potong.substring(potong.indexOf('\n') + 1)
        : potong;
    await berkas.writeAsString(
      '${DateTime.now().toIso8601String()} [INFO] Log dipotong.\n$bersih',
      flush: true,
    );
  }

  Future<Directory> _direktori() => getApplicationDocumentsDirectory();

  Future<File> _berkasLog() async =>
      _berkas ??= File('${(await _direktori()).path}/$namaBerkas');

  Future<File> _berkasPenanda() async =>
      File('${(await _direktori()).path}/$namaPenanda');
}

/// Mencatat perpindahan halaman saat mode debugging menyala.
///
/// Nama diambil dari [RouteSettings.name]; halaman yang tidak diberi nama tetap
/// tercatat sebagai jenis route-nya supaya urutan kejadian tidak bolong.
class PencatatNavigasi extends NavigatorObserver {
  PencatatNavigasi();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? sebelumnya) {
    LogDebug.instance.info('[layar] buka ${_nama(route)}');
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? sebelumnya) {
    LogDebug.instance.info('[layar] tutup ${_nama(route)}');
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute == null) return;
    LogDebug.instance.info('[layar] ganti ${_nama(newRoute)}');
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? sebelumnya) {
    LogDebug.instance.info('[layar] lepas ${_nama(route)}');
  }

  String _nama(Route<dynamic> route) {
    final nama = route.settings.name;
    if (nama != null && nama.isNotEmpty) return nama;
    return route.runtimeType.toString();
  }
}
