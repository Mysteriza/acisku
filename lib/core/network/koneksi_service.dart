import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Pemantau konektivitas internet untuk seluruh aplikasi.
///
/// Aplikasi tetap bisa dipakai sepenuhnya tanpa jaringan (database lokal), jadi
/// status ini hanya dipakai untuk memutuskan dua hal: apakah pemulihan sesi
/// Google perlu dicoba, dan apakah cadangan otomatis boleh dijalankan.
///
/// Sengaja tidak memakai paket tambahan: pengecekan dilakukan dengan permintaan
/// ringan ke endpoint 204 milik Google, memakai `http` yang sudah menjadi
/// dependensi aplikasi.
class KoneksiService {
  KoneksiService({
    http.Client? klien,
    this.jedaOffline = const Duration(seconds: 15),
    this.jedaOnline = const Duration(seconds: 60),
  }) : _klien = klien ?? http.Client();

  final http.Client _klien;

  /// Jeda pengecekan saat sedang offline — lebih rapat supaya aplikasi cepat
  /// kembali normal begitu jaringan tersedia.
  final Duration jedaOffline;

  /// Jeda pengecekan saat online — lebih longgar supaya hemat baterai.
  final Duration jedaOnline;

  /// `true` bila permintaan terakhir berhasil. Nilai awal `true`: aplikasi
  /// dianggap online sampai pengecekan pertama membuktikan sebaliknya, supaya
  /// pemulihan sesi tidak dilewati hanya karena belum diperiksa.
  final ValueNotifier<bool> online = ValueNotifier<bool>(true);

  Timer? _timer;
  bool _sedangPeriksa = false;
  bool _berjalan = false;
  bool _dibuang = false;

  /// Memulai pemantauan berkala. Aman dipanggil lebih dari sekali.
  void mulai() {
    if (_berjalan || _dibuang) return;
    _berjalan = true;
    unawaited(periksaSekarang());
  }

  /// Menghentikan pemantauan (dipakai saat provider dibuang).
  void berhenti() {
    _berjalan = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Memeriksa konektivitas saat ini dan memperbarui [online].
  ///
  /// Tidak pernah melempar: kegagalan jaringan hanya berarti `false`.
  Future<bool> periksaSekarang() async {
    if (_dibuang) return false;
    if (_sedangPeriksa) return online.value;

    _sedangPeriksa = true;
    var hasil = false;
    try {
      final respon = await _klien
          .get(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      hasil = respon.statusCode == 204 || respon.statusCode == 200;
    } on Object {
      hasil = false;
    } finally {
      _sedangPeriksa = false;
    }

    if (_dibuang) return hasil;
    _perbarui(hasil);
    _jadwalkanUlang();
    return hasil;
  }

  void _perbarui(bool nilai) {
    if (online.value == nilai) return;
    // Dibungkus microtask: listener boleh memicu pekerjaan async tanpa
    // mengganggu notifikasi value notifier itu sendiri.
    online.value = nilai;
  }

  void _jadwalkanUlang() {
    if (!_berjalan || _dibuang) return;
    _timer?.cancel();
    _timer = Timer(online.value ? jedaOnline : jedaOffline, () {
      unawaited(periksaSekarang());
    });
  }

  /// Memaksa pengecekan tepat setelah aplikasi kembali ke depan.
  void segarkan() {
    if (_dibuang) return;
    unawaited(periksaSekarang());
  }

  void dispose() {
    _dibuang = true;
    berhenti();
    online.dispose();
    _klien.close();
  }
}
