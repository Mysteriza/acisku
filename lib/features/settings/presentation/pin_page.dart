import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/auto_backup.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/providers.dart';
import '../../../core/security/backup_key.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/pin_pad.dart';

enum _Mode { selecting, verifyReplace, verifyTurnitoff, newPin, repeat }

/// Application PIN management: enable, change or disable.
///
/// Every change must pass valid PIN verification, however
/// This session is now open. Without it, whoever holds the device is
/// When it's unlocked, you can change or turn off the lock as you like.
class PinPage extends ConsumerStatefulWidget {
  const PinPage({super.key});

  @override
  ConsumerState<PinPage> createState() => _PinPageState();
}

class _PinPageState extends ConsumerState<PinPage> {
  static const int _length = 6;

  _Mode _mode = _Mode.selecting;
  bool _loading = true;
  bool _availablePin = false;
  bool _busy = false;
  String _pin = '';
  String _newPin = '';
  String? _error;
  int _remainingSecond = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final available = await ref.read(pinHasherProvider).isConfigured();
    if (!mounted) return;
    setState(() {
      _availablePin = available;
      _loading = false;
    });
  }

  Future<void> _type(String digit) async {
    if (_busy || _remainingSecond > 0 || _pin.length >= _length) return;

    final fresh = '$_pin$digit';
    setState(() {
      _pin = fresh;
      _error = null;
    });
    if (fresh.length == _length) await _proses(fresh);
  }

  void _delete() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _proses(String pin) async {
    switch (_mode) {
      case _Mode.verifyReplace:
        await _verify(
          pin,
          next: () async {
            setState(() {
              _mode = _Mode.newPin;
              _pin = '';
            });
          },
        );
      case _Mode.verifyTurnitoff:
        await _verify(pin, next: _requestConfirmTurnitoff);
      case _Mode.newPin:
        setState(() {
          _newPin = pin;
          _pin = '';
          _mode = _Mode.repeat;
        });
      case _Mode.repeat:
        if (pin != _newPin) {
          setState(() {
            _pin = '';
            _error = 'PIN tidak sama. Ulangi PIN baru.';
          });
          return;
        }
        await _saveNewPin();
      case _Mode.selecting:
        return;
    }
  }

  Future<void> _verify(
    String pin, {
    required Future<void> Function() next,
  }) async {
    setState(() => _busy = true);
    // Via tryPin instead of verify: test breaks are saved in secure storage
    // and must apply across screens. Calling verify immediately creates a screen
    // it can be guessed infinitely just by going in and out of the page.
    final results = await ref.read(pinHasherProvider).tryPin(pin);
    if (!mounted) return;

    if (results.suitable) {
      setState(() {
        _busy = false;
        _pin = '';
      });
      await next();
      return;
    }

    final pause = results.pause.inSeconds;
    setState(() {
      _pin = '';
      _busy = false;
      _error = pause > 0
          ? 'Terlalu banyak percobaan. Tunggu $pause detik.'
          : 'PIN salah. Coba lagi.';
    });
    if (pause > 0) _startCompute(pause);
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

  Future<void> _saveNewPin() async {
    setState(() => _busy = true);

    final hasher = ref.read(pinHasherProvider);
    await hasher.setPin(_newPin);
    await hasher.resetFailed();
    LogDebug.instance.info(
      '[keamanan] PIN ${_availablePin ? 'diperbarui' : 'diaktifkan'}.',
    );
    // The session backup key was derived from the previous PIN (or from a PIN
    // typed only for one manual backup); derive the next backup from the new
    // stored PIN.
    ref.read(backupKeyProvider.notifier).forget();
    ref.read(updateSecurityProvider.notifier).state++;
    ref.read(backupAutomaticallyProvider).notifyDataChanged();

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(_availablePin ? 'PIN diperbarui.' : 'PIN aktif kembali.'),
      ),
    );
  }

  Future<void> _requestConfirmTurnitoff() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Matikan PIN?'),
        content: const Text(
          'Mulai sekarang Acisku terbuka tanpa PIN, jadi siapa pun yang '
          'memegang perangkat ini bisa melihat catatan keuanganmu.\n\n'
          'Sidik jari ikut dimatikan. Catatan tetap terenkripsi dan bisa '
          'dinyalakan lagi kapan saja lewat halaman ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Matikan PIN'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _busy = true);
    await ref.read(pinHasherProvider).delete();
    LogDebug.instance.info('[keamanan] PIN dimatikan.');
    // Without a stored PIN automatic backup can no longer derive its key.
    ref.read(backupKeyProvider.notifier).forget();
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setBiometricActive(false);
    ref.read(updateSecurityProvider.notifier).state++;
    ref.read(backupAutomaticallyProvider).notifyDataChanged();

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('PIN dimatikan. Acisku terbuka tanpa kunci.'),
      ),
    );
  }

  void _startEdit(_Mode mode) {
    setState(() {
      _mode = mode;
      _pin = '';
      _newPin = '';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('PIN aplikasi')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Spacing.lg),
                  child: _mode == _Mode.selecting
                      ? _option(themeData)
                      : _input(themeData),
                ),
              ),
            ),
    );
  }

  Widget _option(ThemeData themeData) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          _availablePin ? Icons.lock_outline : Icons.lock_open,
          size: 40,
          color: themeData.colorScheme.primary,
        ),
        const SizedBox(height: Spacing.md),
        Text(
          _availablePin ? 'PIN aktif' : 'PIN tidak aktif',
          style: themeData.textTheme.titleMedium,
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          _availablePin
              ? 'Acisku meminta PIN saat dibuka atau setelah ditinggalkan.'
              : 'Acisku terbuka tanpa kunci. Catatan tetap terenkripsi.',
          textAlign: TextAlign.center,
          style: themeData.textTheme.bodySmall,
        ),
        const SizedBox(height: Spacing.xl),
        if (_availablePin) ...[
          FilledButton.tonal(
            onPressed: () => _startEdit(_Mode.verifyReplace),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetTouch),
            ),
            child: const Text('Ganti PIN'),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton(
            onPressed: () => _startEdit(_Mode.verifyTurnitoff),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetTouch),
              foregroundColor: themeData.colorScheme.error,
            ),
            child: const Text('Matikan PIN'),
          ),
        ] else
          FilledButton(
            onPressed: () => _startEdit(_Mode.newPin),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetTouch),
            ),
            child: const Text('Aktifkan PIN'),
          ),
        const SizedBox(height: Spacing.lg),
        Text(
          'PIN disimpan sebagai hash Argon2id, bukan angka aslinya, dan tidak '
          'bisa dipulihkan bila lupa. Kalau itu terjadi, pasang ulang Acisku '
          'lalu pulihkan dari backup cloud.',
          textAlign: TextAlign.center,
          style: themeData.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _input(ThemeData themeData) {
    final title = switch (_mode) {
      _Mode.verifyReplace || _Mode.verifyTurnitoff => 'Masukkan PIN saat ini',
      _Mode.newPin => _availablePin ? 'PIN baru' : 'Buat PIN',
      _Mode.repeat => 'Ulangi PIN baru',
      _Mode.selecting => '',
    };
    final description = switch (_mode) {
      _Mode.verifyReplace => 'Untuk mengganti PIN yang sekarang dipakai.',
      _Mode.verifyTurnitoff =>
        'Untuk memastikan yang mematikan PIN memang '
            'pemilik perangkat ini.',
      _Mode.newPin => 'Enam angka. Hindari tanggal lahir atau angka berulang.',
      _Mode.repeat =>
        'Ketik sekali lagi untuk memastikan tidak ada salah ketik.',
      _Mode.selecting => '',
    };

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(title, style: themeData.textTheme.headlineSmall),
        const SizedBox(height: Spacing.xs),
        Text(
          description,
          textAlign: TextAlign.center,
          style: themeData.textTheme.bodySmall,
        ),
        const SizedBox(height: Spacing.xl),
        PinPad(
          length: _length,
          filled: _pin.length,
          error: _error,
          disabled: _busy || _remainingSecond > 0,
          onType: _type,
          onDelete: _delete,
        ),
        const SizedBox(height: Spacing.lg),
        TextButton(
          onPressed: _busy ? null : () => _startEdit(_Mode.selecting),
          child: const Text('Batal'),
        ),
      ],
    );
  }
}
