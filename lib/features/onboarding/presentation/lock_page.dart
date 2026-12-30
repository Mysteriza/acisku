import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/backup_crypto.dart';
import '../../../core/providers.dart';
import '../../../core/security/app_lock_controller.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

/// Lock screen. Rendered on the first frame, without splash.
///
/// Fingerprinting is the main way: dialogue is requested **once** automatically,
/// after a short pause for the transition to the lock screen to complete first. After that
/// the dialog only appears when the user presses the button itself — that way
/// closing a dialog never triggers a new dialog.
class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage>
    with WidgetsBindingObserver {
  static const int lengthPin = 6;

  /// A short pause after the application is completely up front, to let the
  /// screen transition settle before requesting biometrics.
  static const Duration _pauseAutomatically = Duration(milliseconds: 350);

  String _pin = '';
  String? _error;
  bool _busy = false;
  int _remainingSecond = 0;
  Timer? _timer;

  /// Fingerprint ready to use (enabled in settings + device supports).
  bool _biometricReady = false;

  /// Is showing dialogue. Prevent two requests at once, and always
  /// returned to `false` so the button never goes "off" permanently.
  bool _requesting = false;

  /// Automatic retry only once per key session.
  bool _automaticallyUsed = false;

  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Automated trials wait for the application to be completely up front.
  ///
  /// When the application is opened, the system animation may still be running; ask for fingerprints
  /// finger at that time makes the OS immediately close the dialog. The request was postponed
  /// for a while and keep it `_otomatisDipakai`, so it can't be repeated.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_open) {
      unawaited(_tryBiometricDelayed());
    }
  }

  /// Request fingerprint once once app is stable on front.
  Future<void> _tryBiometricDelayed() async {
    await Future<void>.delayed(_pauseAutomatically);
    if (!mounted || _open) return;
    await _tryBiometric(automatically: true);
  }

  /// `true` when the application is in front and completely visible.
  bool get _inFront {
    final status = WidgetsBinding.instance.lifecycleState;
    return status == null || status == AppLifecycleState.resumed;
  }

  Future<void> _start() async {
    final remaining = await ref.read(pinHasherProvider).remainingLocked();
    if (remaining > Duration.zero) _startCompute(remaining.inSeconds);

    if (!await _prepareBiometric()) return;

    // If you are in front now, wait a moment and then ask once. When
    // not yet, `didChangeAppLifecycleState` that will trigger it after the screen
    // really active.
    await Future<void>.delayed(_pauseAutomatically);
    if (!mounted || _open) return;
    await _tryBiometric(automatically: true);
  }

  void _startCompute(int second) {
    _timer?.cancel();
    setState(() => _remainingSecond = second);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_remainingSecond <= 1) {
        t.cancel();
        setState(() {
          _remainingSecond = 0;
          _error = null;
        });
      } else {
        setState(() => _remainingSecond--);
      }
    });
  }

  Future<bool> _prepareBiometric() async {
    if (!await ref.read(pinHasherProvider).isConfigured()) return false;
    final settings = await ref.read(settingsRepositoryProvider.future);
    if (!await settings.biometricActive()) return false;
    if (!await ref.read(biometricServiceProvider).available()) return false;
    if (mounted && !_biometricReady) setState(() => _biometricReady = true);
    return true;
  }

  Future<void> _tryBiometric({bool automatically = false}) async {
    if (_requesting || _open) return;
    if (_busy || _remainingSecond > 0) return;

    if (automatically) {
      if (_automaticallyUsed) return;
      // The fingerprint dialog requested when the application is not yet in front will be
      // the system immediately closes, then the user has to scan twice.
      // The autotest waits until it is actually visible.
      if (!_inFront) return;
      _automaticallyUsed = true;
    }

    if (!_biometricReady && !await _prepareBiometric()) return;

    _requesting = true;
    final service = ref.read(biometricServiceProvider);
    var success = false;
    try {
      success = await service.request();
    } finally {
      _requesting = false;
    }

    if (!mounted) return;
    if (success) {
      _open = true;
      await ref.read(pinHasherProvider).resetFailed();
      widget.onOpen();
      return;
    }

    // Only technical failures are notified; user who closes the dialog
    // yourself, just continue with the PIN without a message.
    final message = service.messageError;
    if (message != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$message Pakai PIN di bawah.')));
    }
  }

  /// Prepare a backup key from a stored PIN hash.
  ///
  /// The hash is already in Keystore, so just deriving it via HKDF — no
  /// there is Argon2id which must be re-run and the PIN no longer needs to be remembered
  /// when backing up.
  Future<void> _saveBackupKey() async {
    final material = await ref.read(pinHasherProvider).backupMaterial();
    if (material == null) return;
    final key = await BackupKey.fromHashPin(
      material.hash,
      pinSalt: material.salt,
    );
    if (!mounted) return;
    ref.read(backupKeyProvider.notifier).save(key);
  }

  Future<void> _type(String digit) async {
    if (_busy || _remainingSecond > 0) return;
    if (_pin.length >= lengthPin) return;

    final fresh = '$_pin$digit';
    setState(() {
      _pin = fresh;
      _error = null;
    });

    if (fresh.length == lengthPin) await _check(fresh);
  }

  void _delete() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _check(String pin) async {
    setState(() => _busy = true);
    final hasher = ref.read(pinHasherProvider);
    final suitable = await hasher.verify(pin);

    if (!mounted) return;

    if (suitable) {
      _open = true;
      await hasher.resetFailed();
      // The backup key is prepared from the stored PIN hash, so that
      // backing up no need to ask for the PIN again during this session. Prepared
      // BEFORE this page is closed: after `onTerbuka` lock screen is removed,
      // so `ref` is no longer valid.
      await _saveBackupKey();
      widget.onOpen();
      return;
    }

    final pause = await hasher.recordFailed();
    if (!mounted) return;
    setState(() {
      _pin = '';
      _busy = false;
      _error = pause > 0
          ? 'Terlalu banyak percobaan. Tunggu $pause detik.'
          : 'PIN salah. Coba lagi.';
    });
    if (pause > 0) _startCompute(pause);
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    // Exiting the app is only permitted from Home (with confirmation),
    // so the back button on the lock screen doesn't close the app.
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, limit) {
              // When the cellphone is rotated horizontally, the screen height is only ~390 dp. Logos and
              // large gaps make the bottom row of numbers go off the screen, so
              // in this mode the display is compressed.
              final short = limit.maxHeight < 560;

              return Center(
                child: SingleChildScrollView(
                  // Extra bottom space in landscape mode: last row of numbers
                  // If there is no spacing, the navigation bar will be closed
                  // floating gesture at the bottom edge of the screen.
                  padding: EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.lg,
                    Spacing.lg,
                    short ? Spacing.xxl : Spacing.lg,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!short) ...[
                        Image.asset(
                          'assets/branding/logo.png',
                          width: 64,
                          height: 64,
                        ),
                        const SizedBox(height: Spacing.lg),
                      ],
                      Text(
                        'Masukkan PIN',
                        style: themeData.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        _remainingSecond > 0
                            ? 'Coba lagi dalam $_remainingSecond detik'
                            : 'Acisku terkunci',
                        style: themeData.textTheme.bodySmall,
                      ),
                      SizedBox(height: short ? Spacing.sm : Spacing.xl),
                      PinPad(
                        length: lengthPin,
                        filled: _pin.length,
                        error: _error,
                        disabled: _busy || _remainingSecond > 0,
                        sizeButton: short ? 48 : 72,
                        dense: short,
                        onType: _type,
                        onDelete: _delete,
                        // The fingerprint button occupies the empty slot to the left of the numbers
                        // 0, so there is no wasted space on the number pad.
                        onBiometric: _biometricReady && !_busy
                            ? () => _tryBiometric()
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
