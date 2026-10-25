import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../providers.dart';

enum StatusKunci { terkunci, terbuka }

/// Pembungkus `local_auth` dengan penanganan galat yang tidak melempar ke UI.
class BiometricService {
  BiometricService({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  Future<bool> tersedia() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final jenis = await _auth.getAvailableBiometrics();
      return jenis.isNotEmpty;
    } on Exception {
      return false;
    }
  }

  Future<bool> minta() async {
    try {
      // local_auth 3.x memakai parameter langsung, bukan AuthenticationOptions.
      return await _auth.authenticate(
        localizedReason: 'Buka Acisku',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on Exception {
      return false;
    }
  }
}

final biometricServiceProvider =
    Provider<BiometricService>((ref) => BiometricService());

/// Status kunci aplikasi. Awal selalu terkunci supaya isi tidak pernah
/// terlihat sebelum autentikasi.
class AppLockController extends Notifier<StatusKunci> {
  @override
  StatusKunci build() => StatusKunci.terkunci;

  void buka() => state = StatusKunci.terbuka;

  void kunci() => state = StatusKunci.terkunci;

  Future<bool> bukaDenganPin(String pin) async {
    final cocok = await ref.read(pinHasherProvider).verify(pin);
    if (cocok) state = StatusKunci.terbuka;
    return cocok;
  }
}

final appLockProvider =
    NotifierProvider<AppLockController, StatusKunci>(AppLockController.new);

/// PIN sudah diatur atau belum. Menentukan apakah layar kunci perlu PIN.
final pinTerpasangProvider = FutureProvider<bool>((ref) {
  return ref.watch(pinHasherProvider).sudahDiatur();
});
