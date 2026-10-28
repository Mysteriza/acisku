import 'package:flutter/services.dart';

import '../notifications/notification_service.dart';
import '../voice/speech_service.dart';

/// Permintaan izin yang memang butuh persetujuan pengguna di Android.
///
/// Setiap izin diminta lewat API resmi plugin-nya, sehingga dialog yang muncul
/// adalah dialog sistem operasi — bukan dialog buatan aplikasi:
///
/// - Notifikasi → `flutter_local_notifications` (`POST_NOTIFICATIONS`,
///   Android 13+).
/// - Mikrofon → `speech_to_text` (`RECORD_AUDIO`), diminta saat mesin
///   pengenal suara diinisialisasi.
///
/// Izin lain di manifest (`INTERNET`, `ACCESS_NETWORK_STATE`,
/// `USE_BIOMETRIC`) berstatus normal dan tidak punya dialog izin.
class IzinService {
  IzinService({NotificationService? notifikasi, SpeechService? suara})
    : _notifikasi = notifikasi ?? NotificationService(),
      _suara = suara ?? SpeechService();

  final NotificationService _notifikasi;
  final SpeechService _suara;

  /// Kanal ke `MainActivity` untuk membaca status izin tanpa dialog.
  static const MethodChannel _kanal = MethodChannel('acisku/izin');

  /// Mengembalikan `true` bila notifikasi diizinkan.
  Future<bool> mintaNotifikasi() async {
    try {
      await _notifikasi.siapkan();
      return await _notifikasi.mintaIzin();
    } on Object {
      return false;
    }
  }

  /// Mengembalikan `true` bila mikrofon diizinkan dan bisa dipakai.
  Future<bool> mintaMikrofon() async {
    try {
      return await _suara.siapkan(saatSelesai: () {});
    } on Object {
      return false;
    }
  }

  /// Status izin yang sedang berlaku, tanpa memunculkan dialog apa pun.
  ///
  /// `null` berarti status tidak bisa dibaca (mis. saat pengujian unit tanpa
  /// platform Android). Pemanggil harus memperlakukan ini sebagai "belum
  /// diketahui", bukan "belum diizinkan".
  Future<({bool notifikasi, bool mikrofon, bool aksesNotifikasi})?>
  status() async {
    try {
      final hasil = await _kanal.invokeMapMethod<String, dynamic>('status');
      if (hasil == null) return null;
      return (
        notifikasi: hasil['notifikasi'] == true,
        mikrofon: hasil['mikrofon'] == true,
        aksesNotifikasi: hasil['aksesNotifikasi'] == true,
      );
    } on Object {
      return null;
    }
  }

  /// Membuka layar "Akses notifikasi" milik sistem.
  ///
  /// Akses notifikasi tidak punya dialog izin, jadi satu-satunya jalan adalah
  /// mengantar pengguna ke Pengaturan Android. `false` berarti layar itu tidak
  /// bisa dibuka di perangkat ini.
  Future<bool> bukaAksesNotifikasi() async {
    try {
      return await _kanal.invokeMethod<bool>('bukaAksesNotifikasi') ?? false;
    } on Object {
      return false;
    }
  }

  /// Membuka layar **Voice input** milik HP.
  ///
  /// Bahasa pengenalan suara dan paket bahasanya hanya bisa diatur di sana,
  /// bukan dari dalam aplikasi. `false` berarti layar itu tidak bisa dibuka.
  Future<bool> bukaPengaturanSuara() async {
    try {
      return await _kanal.invokeMethod<bool>('bukaPengaturanSuara') ?? false;
    } on Object {
      return false;
    }
  }
}
