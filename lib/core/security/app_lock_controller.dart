import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

enum StatusKunci { terkunci, terbuka }

/// Pembungkus `local_auth` dengan penanganan galat yang tidak melempar ke UI.
class BiometricService {
  BiometricService({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// Pesan terakhir saat permintaan gagal karena masalah teknis/perangkat,
  /// bukan karena pengguna menutup dialog. `null` berarti senyap.
  String? pesanGalat;

  Future<bool> tersedia() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final jenis = await _auth.getAvailableBiometrics();
      return jenis.isNotEmpty;
    } on Exception {
      return false;
    }
  }

  /// Menampilkan dialog sidik jari.
  ///
  /// `persistAcrossBackgrounding: false` penting: dengan nilai `true`, dialog
  /// ikut menunggu saat aplikasi kehilangan fokus (mis. dialog sistem atau
  /// notifikasi yang menutupi layar), sehingga future-nya menggantung dan
  /// tombol sidik jari terasa tidak merespons.
  Future<bool> minta() async {
    pesanGalat = null;
    try {
      return await _auth.authenticate(
        localizedReason: 'Buka Acisku',
        biometricOnly: true,
        persistAcrossBackgrounding: false,
      );
    } on PlatformException catch (galat) {
      pesanGalat = switch (galat.code) {
        'no_fragment_activity' =>
          'Pembaca sidik jari butuh activity berbasis fragment. Pasang ulang '
              'aplikasi versi terbaru.',
        'NotAvailable' ||
        'NotEnrolled' ||
        'PasscodeNotSet' => 'Sidik jari belum terdaftar di perangkat ini.',
        'LockedOut' || 'PermanentlyLockedOut' =>
          'Sidik jari terkunci sementara. Pakai PIN dulu.',
        _ => null,
      };
      return false;
    } on Exception {
      return false;
    }
  }
}

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => BiometricService(),
);

/// Status kunci aplikasi. Awal selalu terkunci supaya isi tidak pernah
/// terlihat sebelum autentikasi.
class AppLockController extends Notifier<StatusKunci> {
  @override
  StatusKunci build() => StatusKunci.terkunci;

  void buka() => state = StatusKunci.terbuka;

  void kunci() => state = StatusKunci.terkunci;
}

final appLockProvider = NotifierProvider<AppLockController, StatusKunci>(
  AppLockController.new,
);

/// Aturan kapan aplikasi perlu dikunci lagi setelah pengguna meninggalkannya.
///
/// Dipisah dari widget supaya bisa diuji tanpa menunggu jam dinding atau
/// memalsukan siklus hidup aplikasi.
bool perluKunciUlang({
  required Duration jeda,
  required DateTime keluarPada,
  required DateTime kembaliPada,
}) {
  // Setelan "Segera" berarti tidak ada tenggang sama sekali.
  if (jeda <= Duration.zero) return true;
  return kembaliPada.difference(keluarPada) >= jeda;
}
