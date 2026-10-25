import 'dart:convert';

import '../db/app_database.dart';
import 'pengingat.dart';

/// Kunci-kunci `app_meta`. Semua nilai di sini bukan rahasia.
abstract final class MetaKey {
  static const tema = 'tema';
  static const biometrikAktif = 'biometrik_aktif';
  static const autoLockDetik = 'auto_lock_detik';
  static const onboardingSelesai = 'onboarding_selesai';
  static const pinDilewati = 'pin_dilewati';
  static const pengingatAktif = 'pengingat_aktif';
  static const pengingatJam = 'pengingat_jam';
  static const pengingatMenit = 'pengingat_menit';
  static const pengingatPesan = 'pengingat_pesan';
  static const pengingatDaftar = 'pengingat_daftar_v1';
  static const backupTerakhir = 'backup_terakhir';
  static const backupPerlu = 'backup_perlu';
  static const backupPercobaanTerakhir = 'backup_percobaan_terakhir';
  static const backupGagalTerakhir = 'backup_gagal_terakhir';
  static const modelAi = 'model_ai';
  static const saldoTersembunyi = 'saldo_tersembunyi';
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

  // Backup
  Future<DateTime?> backupTerakhir() async {
    final nilai = await _bacaInt(MetaKey.backupTerakhir);
    if (nilai <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  Future<void> setBackupTerakhir(DateTime waktu) =>
      _tulis(MetaKey.backupTerakhir, '${waktu.millisecondsSinceEpoch}');

  Future<bool> backupPerlu() => _bacaBool(MetaKey.backupPerlu, bawaan: false);
  Future<void> setBackupPerlu(bool nilai) =>
      _tulisBool(MetaKey.backupPerlu, nilai);

  Future<DateTime?> backupPercobaanTerakhir() async {
    final nilai = await _bacaInt(MetaKey.backupPercobaanTerakhir);
    if (nilai <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  Future<void> setBackupPercobaanTerakhir(DateTime waktu) => _tulis(
    MetaKey.backupPercobaanTerakhir,
    '${waktu.millisecondsSinceEpoch}',
  );

  Future<DateTime?> backupGagalTerakhir() async {
    final nilai = await _bacaInt(MetaKey.backupGagalTerakhir);
    if (nilai <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(nilai);
  }

  Future<void> setBackupGagalTerakhir(DateTime waktu) =>
      _tulis(MetaKey.backupGagalTerakhir, '${waktu.millisecondsSinceEpoch}');

  // Model AI
  Future<String?> modelAi() => _baca(MetaKey.modelAi);
  Future<void> setModelAi(String model) => _tulis(MetaKey.modelAi, model);

  // Preferensi sesi yang tetap disimpan karena berguna antar pembukaan
  Future<bool> saldoTersembunyi() =>
      _bacaBool(MetaKey.saldoTersembunyi, bawaan: false);
  Future<void> setSaldoTersembunyi(bool nilai) =>
      _tulisBool(MetaKey.saldoTersembunyi, nilai);
}
