import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

enum LockStatus { locked, open }

/// `local_auth` wrapper with error handling that doesn't throw to the UI.
class BiometricService {
  BiometricService({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// Last message when request failed due to technical/device issues,
  /// not because the user closed the dialog. `null` means silent.
  String? messageError;

  Future<bool> available() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final type = await _auth.getAvailableBiometrics();
      return type.isNotEmpty;
    } on Exception {
      return false;
    }
  }

  /// Displays the fingerprint dialog.
  ///
  /// `persistAcrossBackgrounding: false` important: with value `true`, dialog
  /// participates in waiting when an application loses focus (e.g. system dialog or
  /// notifications that cover the screen), so the future is hanging and
  /// fingerprint button feels unresponsive.
  Future<bool> request({String reason = 'Buka Acisku'}) async {
    messageError = null;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: false,
      );
    } on PlatformException catch (error) {
      messageError = switch (error.code) {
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

/// App lock status. The start is always locked so that the content is never
/// visible before authentication.
class AppLockController extends Notifier<LockStatus> {
  @override
  LockStatus build() => LockStatus.locked;

  void open() => state = LockStatus.open;

  void key() => state = LockStatus.locked;
}

final appLockProvider = NotifierProvider<AppLockController, LockStatus>(
  AppLockController.new,
);

/// Rules for when an app needs to be locked again after a user leaves it.
///
/// Separated from the widget so it can be tested without waiting for the wall clock or
/// fake the application life cycle.
bool necessaryKeyRepeat({
  required Duration pause,
  required DateTime outflowOn,
  required DateTime backOn,
}) {
  // The "Immediate" setting means there is no grace at all.
  if (pause <= Duration.zero) return true;
  return backOn.difference(outflowOn) >= pause;
}
