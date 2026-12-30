import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../security/app_lock_controller.dart';
import '../theme/metrics.dart';

/// Shared biometric switch used by Settings.
///
/// The switch follows three rules everywhere:
/// - it is disabled while no PIN is active;
/// - turning it on always asks for fingerprint authentication first;
/// - only a successful scan enables it and saves the preference.
class BiometricSwitchTile extends ConsumerStatefulWidget {
  const BiometricSwitchTile({
    super.key,
    required this.pinActive,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  /// PIN must be active before biometric unlock may be used.
  final bool pinActive;

  /// Persisted biometric preference.
  final bool value;

  /// Called only after the PIN prerequisite and fingerprint verification pass
  /// (or immediately when turning the switch off).
  final Future<void> Function(bool value) onChanged;

  final bool enabled;

  @override
  ConsumerState<BiometricSwitchTile> createState() =>
      _BiometricSwitchTileState();
}

class _BiometricSwitchTileState extends ConsumerState<BiometricSwitchTile> {
  bool _busy = false;

  Future<void> _changed(bool value) async {
    if (_busy || !widget.enabled || !widget.pinActive) return;
    if (!value) {
      await widget.onChanged(false);
      return;
    }

    setState(() => _busy = true);
    try {
      final service = ref.read(biometricServiceProvider);
      if (!await service.available()) {
        _message(
          'Perangkat ini belum punya sidik jari terdaftar. Atur di Pengaturan '
          'Android lalu coba lagi.',
        );
        return;
      }

      final verified = await service.request(
        reason:
            'Verifikasi sidik jari untuk mengaktifkan buka dengan sidik jari',
      );
      if (!mounted) return;
      if (!verified) {
        _message(
          service.messageError ??
              'Sidik jari tidak terverifikasi. Buka dengan sidik jari tetap '
                  'nonaktif.',
        );
        return;
      }
      await widget.onChanged(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final scheme = themeData.colorScheme;
    final active = widget.pinActive && widget.value;
    final canToggle = widget.pinActive && widget.enabled && !_busy;

    final subtitle = !widget.pinActive
        ? 'Aktifkan PIN dulu untuk memakai sidik jari.'
        : _busy
        ? 'Memverifikasi sidik jari…'
        : active
        ? 'Aktif. PIN tetap dipakai sebagai cadangan.'
        : 'Aktifkan dengan memindai sidik jari terlebih dahulu.';

    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      secondary: Icon(
        Icons.fingerprint_rounded,
        color: active || canToggle ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(
        'Buka dengan sidik jari',
        style: themeData.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: themeData.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      value: active,
      onChanged: canToggle ? _changed : null,
    );
  }
}
