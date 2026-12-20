import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/backup_crypto.dart';
import '../../../core/providers.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

/// Creation of a 6 digit PIN. May be skipped, with explicit warning.
class PinSetupPage extends ConsumerStatefulWidget {
  const PinSetupPage({
    super.key,
    required this.onDone,
    required this.onRestore,
  });

  final VoidCallback onDone;

  /// Opening backup recovery: users who reinstalled the app do not
  /// You need to create a new PIN first, because the old PIN will also become the new PIN.
  final VoidCallback onRestore;

  @override
  ConsumerState<PinSetupPage> createState() => _PinSetupPageState();
}

class _PinSetupPageState extends ConsumerState<PinSetupPage> {
  static const int lengthPin = 6;

  String _first = '';
  String _second = '';
  bool _stageConfirm = false;
  bool _busy = false;

  /// Fingerprint is turned on once when the PIN is created; sole control in
  /// lock screen is the icon in the left slot of number 0. Users who don't want to
  /// using it can be turned off via Settings.
  static const bool _biometric = true;
  String? _error;

  String get _active => _stageConfirm ? _second : _first;

  void _setActive(String value) {
    if (_stageConfirm) {
      _second = value;
    } else {
      _first = value;
    }
  }

  Future<void> _type(String digit) async {
    if (_busy || _active.length >= lengthPin) return;

    setState(() {
      _setActive('$_active$digit');
      _error = null;
    });

    if (_active.length < lengthPin) return;

    if (!_stageConfirm) {
      setState(() => _stageConfirm = true);
      return;
    }

    if (_first != _second) {
      setState(() {
        _second = '';
        _error = 'PIN tidak sama. Ulangi konfirmasi.';
      });
      return;
    }

    setState(() => _busy = true);
    await ref.read(pinHasherProvider).setPin(_first);
    await ref.read(pinHasherProvider).resetFailed();
    await ref
        .read(settingsRepositoryProvider.future)
        .then((repo) => repo.setBiometricActive(_biometric));
    // The backup key is prepared now from the newly created PIN hash, in order
    // the first backup doesn't ask for the PIN again.
    final material = await ref.read(pinHasherProvider).backupMaterial();
    if (!mounted) return;
    if (material != null) {
      final key = await BackupKey.fromHashPin(
        material.hash,
        pinSalt: material.salt,
      );
      if (!mounted) return;
      ref.read(backupKeyProvider.notifier).save(key);
    }
    widget.onDone();
  }

  void _delete() {
    if (_busy || _active.isEmpty) return;
    setState(() => _setActive(_active.substring(0, _active.length - 1)));
  }

  Future<void> _skip() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lewati PIN?'),
        content: const Text(
          'Tanpa PIN, siapa pun yang memegang perangkat ini bisa membuka '
          'Acisku dan melihat seluruh catatan keuangan Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tetap lewati'),
          ),
        ],
      ),
    );
    if (yakin == true) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    // Screenshots and screen recordings are intentionally left active throughout
    // applications, including this PIN page.
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _stageConfirm ? 'Ulangi PIN' : 'Buat PIN',
                  style: themeData.textTheme.headlineSmall,
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  'Enam angka. Dipakai membuka Acisku dan melindungi catatan '
                  'Anda bila perangkat dipinjam orang lain.',
                  textAlign: TextAlign.center,
                  style: themeData.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                PinPad(
                  length: lengthPin,
                  filled: _active.length,
                  error: _error,
                  disabled: _busy,
                  onType: _type,
                  onDelete: _delete,
                ),
                const SizedBox(height: Spacing.lg),
                OutlinedButton.icon(
                  onPressed: _busy ? null : widget.onRestore,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(Spacing.targetTouch),
                  ),
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  label: const Text('Sudah punya cadangan? Pulihkan'),
                ),
                const SizedBox(height: Spacing.sm),
                TextButton(
                  onPressed: _busy ? null : _skip,
                  child: const Text('Lewati untuk sekarang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
