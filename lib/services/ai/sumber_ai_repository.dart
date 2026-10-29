import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/crypto/key_manager.dart';
import '../../core/settings/settings_repository.dart';
import 'sumber_ai.dart';

/// Daftar sumber AI dan kuncinya.
///
/// Dua tempat penyimpanan, sesuai sifat datanya:
/// - **daftar** (penyedia, nama, model, urutan) di preferensi database — bukan
///   rahasia, tetapi **tidak ikut cadangan**: daftar tanpa kunci di perangkat
///   baru hanya menampilkan sumber yang tidak bisa dipakai.
/// - **kunci** di Android Keystore dengan nama `ai_kunci_<id>_v1`, satu per
///   sumber. Namespace sendiri supaya kunci AI tidak bisa menghapus kunci
///   database atau token cadangan.
class SumberAiRepository {
  SumberAiRepository({
    required this.pengaturan,
    FlutterSecureStorage? penyimpanan,
  }) : _penyimpanan = penyimpanan ?? const FlutterSecureStorage();

  final SettingsRepository pengaturan;
  final FlutterSecureStorage _penyimpanan;

  static const AndroidOptions _opsi = AndroidOptions(resetOnError: false);

  static String namaKunci(String id) => 'ai_kunci_${id}_v1';

  Future<List<SumberAi>> daftar() async =>
      SumberAi.daftarDariJson(await pengaturan.sumberAi());

  Future<void> simpanDaftar(List<SumberAi> daftar) =>
      pengaturan.setSumberAi(SumberAi.keJson(daftar));

  /// Menambah atau mengganti satu sumber; urutan daftar = urutan percobaan.
  Future<void> simpan(SumberAi sumber) async {
    final daftar = await this.daftar();
    final indeks = daftar.indexWhere((s) => s.id == sumber.id);
    if (indeks < 0) {
      await simpanDaftar([...daftar, sumber]);
    } else {
      final baru = [...daftar]..[indeks] = sumber;
      await simpanDaftar(baru);
    }
  }

  Future<void> hapus(String id) async {
    final daftar = await this.daftar();
    await simpanDaftar([
      for (final s in daftar)
        if (s.id != id) s,
    ]);
    await hapusKunci(id);
  }

  Future<String?> kunci(String id) async {
    final nilai = await _penyimpanan.read(key: namaKunci(id), aOptions: _opsi);
    if (nilai == null || nilai.trim().isEmpty) return null;
    return nilai.trim();
  }

  Future<void> simpanKunci(String id, String kunci) => _penyimpanan.write(
    key: namaKunci(id),
    value: kunci.trim(),
    aOptions: _opsi,
  );

  Future<void> hapusKunci(String id) =>
      _penyimpanan.delete(key: namaKunci(id), aOptions: _opsi);

  /// Sumber aktif yang punya kunci, menurut urutan penyimpanan.
  Future<List<SumberAi>> siapPakai() async {
    final hasil = <SumberAi>[];
    for (final s in await daftar()) {
      if (!s.aktif) continue;
      if (await kunci(s.id) == null) continue;
      hasil.add(s);
    }
    return hasil;
  }

  /// Memindahkan kunci Google tunggal dari versi sebelumnya ke daftar sumber.
  ///
  /// Sebelum ada sumber banyak, aplikasi menyimpan satu kunci Google di
  /// [KunciAman.kunciAi]. Kunci itu **tidak boleh hilang diam-diam**: ia
  /// dipindahkan menjadi sumber `Google AI` lalu dihapus dari tempat lama, supaya
  /// tetap bisa dilihat, diuji, dan dihapus pemiliknya. Bila pengguna sudah punya
  /// sumber Google sendiri, kunci lama tetap disimpan sebagai sumber terpisah —
  /// menimpa atau membuang kunci milik orang lain bukan hak aplikasi.
  ///
  /// Aman dipanggil berkali-kali: setelah kunci lama dihapus, panggilan
  /// berikutnya tidak melakukan apa pun.
  Future<void> migrasiKunciLama() async {
    final lama = await _penyimpanan.read(key: KunciAman.kunciAi);
    final kunci = lama?.trim();
    if (kunci == null || kunci.isEmpty) return;

    final daftar = await this.daftar();
    final sudahAdaGoogle = daftar.any((s) => s.penyedia == PenyediaAi.google);
    final sumber = SumberAi(
      id: 'ai-lama-${DateTime.now().microsecondsSinceEpoch}',
      penyedia: PenyediaAi.google,
      label: sudahAdaGoogle ? 'Google AI (dari versi lama)' : 'Google AI',
      model: PenyediaAi.google.contohModel,
    );

    await simpanKunci(sumber.id, kunci);
    await simpanDaftar([...daftar, sumber]);
    await _penyimpanan.delete(key: KunciAman.kunciAi);
  }
}
