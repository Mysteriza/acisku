import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/backup_crypto.dart';
import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/settings/runtime_preferences.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';

/// Restore a backup on a new device, before the PIN is created.
///
/// One PIN for one thing: The typed PIN is used to open the spare envelope
/// **and** immediately becomes the application PIN on this device. Without this user
/// having to create a new PIN and then being asked for the old PIN — two inputs for one thing
/// the same.
///
/// Once the PIN is adopted with the salt of the envelope, the local PIN hash is identical to the
/// hash on the originating device, so subsequent backups and restores are on
/// this device runs without a PIN at all.
class RestoreStartPage extends ConsumerStatefulWidget {
  const RestoreStartPage({
    super.key,
    required this.onDone,
    required this.onCancel,
  });

  /// The restore is successful and the application PIN is installed.
  final VoidCallback onDone;

  /// Users choose to just create a new PIN.
  final VoidCallback onCancel;

  @override
  ConsumerState<RestoreStartPage> createState() => _RestoreStartPageState();
}

class _RestoreStartPageState extends ConsumerState<RestoreStartPage> {
  /// Application PIN length. Backup PINs of other lengths can still be used
  /// opens the envelope, but cannot be used to open the lock screen.
  static const int lengthPin = 6;

  final _token = TextEditingController();
  final _pin = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _tokenAvailable = false;
  bool _useTokenOther = false;
  bool _lookToken = false;
  bool _lookPin = false;
  String? _error;

  /// The PIN typed does not match the backup envelope. Shows the path
  /// exit "forgot PIN", because repeating the same PIN will not work.
  bool _pinWrong = false;

  @override
  void initState() {
    super.initState();
    _checkToken();
  }

  @override
  void dispose() {
    _token.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _checkToken() async {
    final remote = ref.read(backupRemoteProvider);
    await remote.prepareToken();
    final available = await remote.haveToken();
    if (!mounted) return;
    setState(() {
      _tokenAvailable = available;
      _loading = false;
    });
  }

  void _messageError(String text) => setState(() => _error = text);

  /// Explains what can be done when the old PIN is not remembered.
  ///
  /// There is no "forget PIN" button: the spare envelope can only be opened with
  /// The PIN is used when backing up, and Acisku does not save a copy of the PIN
  /// as well as a spare key. Therefore the only way out is to start
  /// from nothing — and it should be said as it is, not hidden.
  Future<void> _forgetPin() async {
    final startEmpty = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('PIN lama tidak bisa dipulihkan'),
        content: const Text(
          'Cadangan dikunci oleh PIN yang dipakai saat mencadangkannya. Acisku '
          'tidak menyimpan salinan PIN atau kunci cadangan itu, jadi data di '
          'cloud tidak bisa dibuka tanpa PIN tersebut.\n\n'
          'Yang bisa dilakukan: coba PIN lain, atau mulai dari kosong dengan PIN '
          'baru. Cadangan lama tetap tersimpan di server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Coba lagi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mulai dari kosong'),
          ),
        ],
      ),
    );

    if (startEmpty == true && mounted) widget.onCancel();
  }

  Future<void> _restore() async {
    if (_busy) return;

    final necessaryToken = !_tokenAvailable || _useTokenOther;
    final textToken = _token.text.trim();
    final pin = _pin.text.trim();

    if (necessaryToken && textToken.isEmpty) {
      _messageError('Token belum diisi.');
      return;
    }
    if (pin.length < 4) {
      _messageError('PIN minimal 4 angka.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final service = await ref.read(backupServiceProvider.future);
      if (necessaryToken) {
        await service.saveTokenVerified(textToken);
      }

      final latest = await service.backupLatest();
      if (!mounted) return;
      if (latest == null) {
        setState(() {
          _tokenAvailable = true;
          _useTokenOther = false;
          _error =
              'Token benar, tetapi belum ada backup di server. Pilih "Buat '
              'PIN baru" untuk mulai mencatat dari kosong.';
        });
        return;
      }

      // The PIN is always available on this screen, so the envelope can be opened immediately
      // without separate checks — neither do old backups without envelopes
      // use this PIN to open anything, only as an application PIN.
      final results = await service.restoreBackup(latest, pin: pin);
      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);

      if (pin.length != lengthPin) {
        // The data has been recovered, but PINs other than 6 digits cannot be used on
        // lock screen. Back to PIN creation; the contents of the reserve remain.
        widget.onCancel();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Data dipulihkan. Buat PIN 6 angka untuk membuka Acisku.',
              ),
            ),
          );
        return;
      }

      await _installPin(pin, results.parameterPin);
      if (!mounted) return;

      // Themes and reminders from the backup are used immediately, so the app doesn't
      // it needs to be reopened for the settings to match.
      await applyPreferencesSaved(ref);
      unawaited(syncWidget(ref));
      widget.onDone();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Data dipulihkan · ${results.amountTransaction} transaksi.',
            ),
          ),
        );
    } on PinBackupWrongFailure catch (e) {
      if (mounted) {
        setState(() => _pinWrong = true);
        _messageError(e.message);
      }
    } on AciskuFailure catch (e) {
      if (mounted) _messageError(e.message);
    } on Object {
      if (mounted) {
        _messageError('Pemulihan gagal. Data lokal tidak diubah.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Make [pin] the application PIN, using the salt from the envelope if any.
  Future<void> _installPin(String pin, ParameterPin? parameter) async {
    final hasher = ref.read(pinHasherProvider);
    if (parameter == null) {
      await hasher.setPin(pin);
    } else {
      await hasher.setPinWithSalt(
        pin,
        salt: parameter.salt,
        memory: parameter.memory,
        iteration: parameter.iteration,
        parallel: parameter.parallel,
      );
    }
    await hasher.resetFailed();

    // The session backup key is prepared from the new hash, so that the first backup
    // after recovery does not ask for PIN.
    final material = await hasher.backupMaterial();
    if (material == null) return;
    ref
        .read(backupKeyProvider.notifier)
        .save(
          await BackupKey.fromHashPin(material.hash, pinSalt: material.salt),
        );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final writeToken = !_tokenAvailable || _useTokenOther;

    // The back button returns to PIN creation, not closing the app:
    // This stage is still part of onboarding.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) widget.onCancel();
      },
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(Spacing.lg),
            children: [
              const SizedBox(height: Spacing.lg),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: themeData.colorScheme.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_download_outlined,
                    size: 28,
                    color: themeData.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: Spacing.lg),
              Text(
                'Pulihkan dari cadangan',
                textAlign: TextAlign.center,
                style: themeData.textTheme.headlineSmall,
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                'Masukkan token server dan PIN yang kamu pakai di HP lama. PIN '
                'itu juga jadi PIN Acisku di HP ini, jadi tidak perlu bikin PIN '
                'baru.',
                textAlign: TextAlign.center,
                style: themeData.textTheme.bodySmall,
              ),
              const SizedBox(height: Spacing.xl),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else ...[
                if (!writeToken) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: themeData.colorScheme.primary,
                      ),
                      const SizedBox(width: Spacing.sm),
                      const Expanded(
                        child: Text('Token cadangan siap dipakai.'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _useTokenOther = true;
                                _error = null;
                              }),
                        child: const Text('Ganti'),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.md),
                ] else ...[
                  TextField(
                    controller: _token,
                    obscureText: !_lookToken,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Token cadangan',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _lookToken = !_lookToken),
                        icon: Icon(
                          _lookToken ? Icons.visibility_off : Icons.visibility,
                        ),
                        tooltip: _lookToken ? 'Sembunyikan' : 'Tampilkan',
                      ),
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                ],
                TextField(
                  controller: _pin,
                  autofocus: writeToken == false,
                  obscureText: !_lookPin,
                  keyboardType: TextInputType.number,
                  maxLength: 12,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'PIN dari HP lama',
                    helperText: 'Enam angka.',
                    errorText: _error,
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _lookPin = !_lookPin),
                      icon: Icon(
                        _lookPin ? Icons.visibility_off : Icons.visibility,
                      ),
                      tooltip: _lookPin ? 'Sembunyikan' : 'Tampilkan',
                    ),
                  ),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => unawaited(_restore()),
                ),
                if (_pinWrong) ...[
                  const SizedBox(height: Spacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy ? null : _forgetPin,
                      child: const Text('Lupa PIN lama?'),
                    ),
                  ),
                ],
                const SizedBox(height: Spacing.lg),
                FilledButton(
                  onPressed: _busy ? null : _restore,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetTouch),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Pulihkan sekarang'),
                ),
                const SizedBox(height: Spacing.sm),
                TextButton(
                  onPressed: _busy ? null : widget.onCancel,
                  child: const Text('Mulai dari kosong'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
