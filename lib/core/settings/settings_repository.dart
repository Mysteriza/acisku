import 'dart:convert';

import '../db/app_database.dart';
import 'pengingat.dart';

/// Kunci-kunci `app_meta`. Semua nilai di sini bukan rahasia.
abstract final class MetaKey {
  static const tema = 'tema';
  static const biometrikAktif = 'biometrik_aktif';
  static const autoLockDetik = 'auto_lock_detik';
  static const onboardingSelesai = 'onboarding_selesai';

  /// Izin notifikasi dan mikrofon sudah pernah diminta (boleh ditolak).
  static const izinDiminta = 'izin_diminta';
  static const pengingatAktif = 'pengingat_aktif';
  static const pengingatJam = 'pengingat_jam';
  static const pengingatMenit = 'pengingat_menit';
  static const pengingatPesan = 'pengingat_pesan';
  static const pengingatDaftar = 'pengingat_daftar_v1';
  static const ringkasanMalamAktif = 'ringkasan_malam_aktif';
  static const ringkasanMalamJam = 'ringkasan_malam_jam';
  static const ringkasanMalamMenit = 'ringkasan_malam_menit';
  static const backupTerakhir = 'backup_terakhir';
  static const sidikCadangan = 'backup_sidik_v1';

  /// Kegagalan cadangan yang tidak akan pulih sendiri, sebagai JSON
  /// (`pesan`, `waktu`).
  ///
  /// Hanya kegagalan permanen yang dicatat: jaringan mati adalah keadaan biasa
  /// dan tidak perlu dikejar pengguna. Token yang dicabut, sebaliknya, membuat
  /// setiap cadangan berikutnya ikut gagal — dan dulu itu terjadi tanpa satu
  /// pun pemberitahuan.
  static const backupGagal = 'backup_gagal_v1';

  /// Daftar sumber AI (penyedia, nama, model, urutan) sebagai JSON.
  ///
  /// **Sengaja tidak ikut cadangan**: kuncinya ada di Android Keystore, jadi
  /// memulihkan daftar ini di perangkat lain hanya menghasilkan sumber yang
  /// tidak bisa dipakai.
  static const sumberAi = 'sumber_ai_v1';
  static const saldoTersembunyi = 'saldo_tersembunyi';

  /// Apakah dana target tabungan ikut dijumlahkan ke Total Saldo.
  static const sertakanTargetDiTotal = 'sertakan_target_di_total';

  /// Banner privasi Asisten sudah ditutup sekali oleh pengguna.
  static const privasiAsisten = 'privasi_asisten_v1';

  /// Sakelar "Baca notifikasi bank".
  ///
  /// Nilainya juga ditulis ke penyimpanan milik widget karena sisi Android
  /// (`NotifikasiBankService`) membacanya tanpa Flutter. **Database adalah
  /// sumber kebenaran**: nilainya ikut dicadangkan, lalu disalin ke sisi
  /// Android saat aplikasi jalan dan sesudah pemulihan.
  static const bacaBankAktif = 'baca_bank_aktif';

  /// Sakelar "Mode debugging". Sama seperti [bacaBankAktif], nilainya disalin
  /// ke berkas penanda yang dibaca sebelum database terbuka.
  static const debugAktif = 'debug_aktif';
}

/// Preferensi aplikasi yang tersimpan di database lokal.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<String?> _baca(String kunci) => _db.bacaMeta(kunci);

  Future<void> _tulis(String kunci, String nilai) =>
      _db.tulisMeta(kunci, nilai);

  Future<bool> _bacaBool(String kunci, {bool bawaan = false}) async {
    final nilai = await _baca(kunci);
    if (nilai == null) return bawaan;
    return nilai == '1';
  }

  /// Sama seperti [_bacaBool], tetapi membedakan "belum disimpan" dari "mati".
  Future<bool?> _bacaBoolAtauNull(String kunci) async {
    final nilai = await _baca(kunci);
    if (nilai == null) return null;
    return nilai == '1';
  }

  Future<void> _tulisBool(String kunci, bool nilai) =>
      _tulis(kunci, nilai ? '1' : '0');

  Future<int> _bacaInt(String kunci, {int bawaan = 0}) async {
    final nilai = await _baca(kunci);
    return int.tryParse(nilai ?? '') ?? bawaan;
  }

  // Tema
  Future<String> tema() async => await _baca(MetaKey.tema) ?? 'sistem';
  Future<void> setTema(String nilai) => _tulis(MetaKey.tema, nilai);

  // Biometrik
  Future<bool> biometrikAktif() =>
      _bacaBool(MetaKey.biometrikAktif, bawaan: false);
  Future<void> setBiometrikAktif(bool nilai) =>
      _tulisBool(MetaKey.biometrikAktif, nilai);

  // Auto-lock dalam detik. 0 berarti segera.
  Future<int> autoLockDetik() async =>
      await _bacaInt(MetaKey.autoLockDetik, bawaan: 0);
  Future<void> setAutoLockDetik(int nilai) =>
      _tulis(MetaKey.autoLockDetik, '$nilai');

  // Onboarding
  Future<bool> onboardingSelesai() =>
      _bacaBool(MetaKey.onboardingSelesai, bawaan: false);
  Future<void> setOnboardingSelesai(bool nilai) =>
      _tulisBool(MetaKey.onboardingSelesai, nilai);

  Future<bool> izinDiminta() => _bacaBool(MetaKey.izinDiminta, bawaan: false);
  Future<void> setIzinDiminta(bool nilai) =>
      _tulisBool(MetaKey.izinDiminta, nilai);

  // Pengingat harian
  Future<bool> pengingatAktif() =>
      _bacaBool(MetaKey.pengingatAktif, bawaan: false);
  Future<void> setPengingatAktif(bool nilai) =>
      _tulisBool(MetaKey.pengingatAktif, nilai);

  Future<({int jam, int menit})> pengingatWaktu() async => (
    jam: await _bacaInt(MetaKey.pengingatJam, bawaan: 20),
    menit: await _bacaInt(MetaKey.pengingatMenit, bawaan: 0),
  );

  Future<void> setPengingatWaktu(int jam, int menit) async {
    await _tulis(MetaKey.pengingatJam, '$jam');
    await _tulis(MetaKey.pengingatMenit, '$menit');
  }

  Future<bool> privasiAsistenDibaca() =>
      _bacaBool(MetaKey.privasiAsisten, bawaan: false);

  Future<void> setPrivasiAsistenDibaca(bool nilai) =>
      _tulisBool(MetaKey.privasiAsisten, nilai);

  // Ringkasan saldo harian. Terpisah dari daftar pengingat karena isinya
  // dihitung dari data, bukan pesan tetap yang ditulis pengguna.
  Future<bool> ringkasanMalamAktif() =>
      _bacaBool(MetaKey.ringkasanMalamAktif, bawaan: false);

  Future<void> setRingkasanMalamAktif(bool nilai) =>
      _tulisBool(MetaKey.ringkasanMalamAktif, nilai);

  Future<({int jam, int menit})> ringkasanMalamWaktu() async => (
    jam: await _bacaInt(MetaKey.ringkasanMalamJam, bawaan: 21),
    menit: await _bacaInt(MetaKey.ringkasanMalamMenit, bawaan: 0),
  );

  Future<void> setRingkasanMalamWaktu(int jam, int menit) async {
    await _tulis(MetaKey.ringkasanMalamJam, '$jam');
    await _tulis(MetaKey.ringkasanMalamMenit, '$menit');
  }

  Future<String> pengingatPesan() async =>
      await _baca(MetaKey.pengingatPesan) ??
      'Sudah catat pengeluaran hari ini?';

  Future<void> setPengingatPesan(String pesan) =>
      _tulis(MetaKey.pengingatPesan, pesan);

  /// Daftar pengingat harian, terurut menurut jam.
  ///
  /// Pengingat tunggal versi lama dimigrasikan otomatis menjadi satu entri,
  /// jadi jadwal yang sudah ada tidak hilang saat aplikasi diperbarui.
  Future<List<Pengingat>> pengingatDaftar() async {
    final mentah = await _baca(MetaKey.pengingatDaftar);
    if (mentah != null) {
      try {
        final data = jsonDecode(mentah);
        if (data is List) {
          final hasil = <Pengingat>[];
          for (final item in data) {
            final p = Pengingat.dari(item);
            if (p != null) hasil.add(p);
          }
          hasil.sort((a, b) => a.menitHariIni.compareTo(b.menitHariIni));
          return hasil;
        }
      } on FormatException {
        // Nilai rusak: mulai dari daftar kosong, jangan gagalkan halaman.
      }
    }

    if (await pengingatAktif()) {
      final waktu = await pengingatWaktu();
      final lama = Pengingat(
        id: 'lama',
        jam: waktu.jam,
        menit: waktu.menit,
        pesan: await pengingatPesan(),
      );
      await setPengingatDaftar([lama]);
      return [lama];
    }

    return const [];
  }

  Future<void> setPengingatDaftar(List<Pengingat> daftar) {
    final urut = [...daftar]
      ..sort((a, b) => a.menitHariIni.compareTo(b.menitHariIni));
    return _tulis(
      MetaKey.pengingatDaftar,
      jsonEncode([for (final p in urut) p.toJson()]),
    );
  }

  // Cadangan
  Future<DateTime?> backupTerakhir() async {
    final nilai = await _bacaInt(MetaKey.backupTerakhir);
    if (nilai <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  Future<void> setBackupTerakhir(DateTime waktu) =>
      _tulis(MetaKey.backupTerakhir, '${waktu.millisecondsSinceEpoch}');

  /// Sidik isi cadangan yang terakhir berhasil dikirim.
  ///
  /// Dipakai untuk melewati pengiriman saat isi database tidak berubah sejak
  /// cadangan terakhir.
  Future<String?> sidikCadangan() => _baca(MetaKey.sidikCadangan);
  Future<void> setSidikCadangan(String nilai) =>
      _tulis(MetaKey.sidikCadangan, nilai);

  /// Kegagalan cadangan terakhir yang tidak akan pulih sendiri, atau `null`.
  Future<({String pesan, DateTime waktu})?> backupGagal() async {
    final mentah = await _baca(MetaKey.backupGagal);
    if (mentah == null || mentah.isEmpty) return null;
    try {
      final isi = jsonDecode(mentah);
      if (isi is! Map) return null;
      final pesan = isi['pesan'];
      final cap = isi['waktu'];
      if (pesan is! String || cap is! int) return null;
      return (pesan: pesan, waktu: DateTime.fromMillisecondsSinceEpoch(cap));
    } on FormatException {
      return null;
    }
  }

  Future<void> setBackupGagal(String pesan) => _tulis(
    MetaKey.backupGagal,
    jsonEncode({
      'pesan': pesan,
      'waktu': DateTime.now().millisecondsSinceEpoch,
    }),
  );

  Future<void> hapusBackupGagal() => _tulis(MetaKey.backupGagal, '');

  // Sumber AI
  Future<String?> sumberAi() => _baca(MetaKey.sumberAi);
  Future<void> setSumberAi(String json) => _tulis(MetaKey.sumberAi, json);

  // Preferensi sesi yang tetap disimpan karena berguna antar pembukaan
  Future<bool> saldoTersembunyi() =>
      _bacaBool(MetaKey.saldoTersembunyi, bawaan: false);
  Future<void> setSaldoTersembunyi(bool nilai) =>
      _tulisBool(MetaKey.saldoTersembunyi, nilai);

  // Perhitungan total: target tabungan dihitung seperti dompet secara bawaan.
  Future<bool> sertakanTargetDiTotal() =>
      _bacaBool(MetaKey.sertakanTargetDiTotal, bawaan: true);
  Future<void> setSertakanTargetDiTotal(bool nilai) =>
      _tulisBool(MetaKey.sertakanTargetDiTotal, nilai);

  // Sakelar fitur yang juga dibaca sisi Android
  Future<bool> bacaBankAktif() =>
      _bacaBool(MetaKey.bacaBankAktif, bawaan: false);

  /// Nilai tersimpan, atau `null` bila belum pernah disimpan.
  Future<bool?> bacaBankTersimpan() => _bacaBoolAtauNull(MetaKey.bacaBankAktif);

  Future<void> setBacaBankAktif(bool nilai) =>
      _tulisBool(MetaKey.bacaBankAktif, nilai);

  Future<bool> debugAktif() => _bacaBool(MetaKey.debugAktif, bawaan: false);

  Future<bool?> debugTersimpan() => _bacaBoolAtauNull(MetaKey.debugAktif);

  Future<void> setDebugAktif(bool nilai) =>
      _tulisBool(MetaKey.debugAktif, nilai);
}
