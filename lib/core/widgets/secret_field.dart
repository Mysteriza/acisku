import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../theme/metrics.dart';
import 'pin_dialog.dart';

/// Request permission before secret values are displayed or copied.
///
/// The secret values here are the reserve token and the API key: both provide
/// access to user data if it is leaked, and this application can be borrowed by other people
/// in open condition. Therefore displaying it requires another PIN.
///
/// Verify via [PinHasher.cobaPin], not [PinHasher.verify]: this path
/// must follow the same gradual locking as the lock screen, so that the PIN does not
/// infinitely predictable simply because the dialogue can be opened over and over again.
///
/// If PIN has not been set (newly restored device without PIN), permission
/// given directly: there is nothing to ask, and the user remains
/// open this application.
Future<bool> requestPermissionSecret(
  BuildContext context,
  WidgetRef ref,
) async {
  final hasher = ref.read(pinHasherProvider);
  if (!await hasher.isConfigured()) return true;
  if (!context.mounted) return false;

  final pin = await requestPin(
    context,
    title: 'Konfirmasi PIN',
    message: 'Masukkan PIN untuk menampilkan token dan kunci API.',
  );
  if (pin == null || !context.mounted) return false;

  final results = await hasher.tryPin(pin);
  if (!results.suitable && context.mounted) {
    final message = results.pause > Duration.zero
        ? 'PIN salah. Tunggu ${results.pause.inSeconds} detik sebelum mencoba lagi.'
        : 'PIN salah.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
  return results.suitable;
}

/// Secret row: hidden value, can be displayed and copied.
///
/// The default is locked. The eye and copy button both ask for a PIN first,
/// and after that the line remains open as long as this page is open — requesting
/// A PIN on every tap of the eye would make daily use excruciating.
class SecretField extends ConsumerStatefulWidget {
  const SecretField({
    super.key,
    required this.label,
    required this.nilai,
    this.description,
  });

  final String label;

  /// Full marks. `null` or empty means not set.
  final String? nilai;

  final String? description;

  @override
  ConsumerState<SecretField> createState() => _MedanSecretState();
}

class _MedanSecretState extends ConsumerState<SecretField> {
  bool _open = false;
  bool _visible = false;

  bool get _availableIsi => (widget.nilai ?? '').trim().isNotEmpty;

  /// The beginning and end remain visible; the number of points is fixed so it is wide
  /// the row does not jump when the value is displayed.
  String _samar(String nilai) {
    if (nilai.length <= 8) return '••••••';
    return '${nilai.substring(0, 4)}••••••${nilai.substring(nilai.length - 4)}';
  }

  Future<bool> _makesureOpen() async {
    if (_open) return true;
    final permission = await requestPermissionSecret(context, ref);
    if (!permission || !mounted) return false;
    setState(() => _open = true);
    return true;
  }

  Future<void> _tapMata() async {
    if (!await _makesureOpen()) return;
    if (!mounted) return;
    setState(() => _visible = !_visible);
  }

  Future<void> _copy() async {
    if (!await _makesureOpen()) return;
    final nilai = widget.nilai;
    if (nilai == null || !mounted) return;

    await Clipboard.setData(ClipboardData(text: nilai));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${widget.label} disalin ke papan klip.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final nilai = widget.nilai;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.sm,
        Spacing.xs,
        Spacing.sm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: tema.textTheme.labelSmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _availableIsi
                    ? SelectableText(
                        _visible ? nilai! : _samar(nilai!),
                        maxLines: 2,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      )
                    : Text(
                        'Belum diatur',
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
              if (_availableIsi) ...[
                IconButton(
                  tooltip: _visible ? 'Sembunyikan' : 'Tampilkan',
                  icon: Icon(
                    _visible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: _tapMata,
                ),
                IconButton(
                  tooltip: 'Salin',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: _copy,
                ),
              ],
            ],
          ),
          if (widget.description != null) ...[
            const SizedBox(height: Spacing.xs),
            Text(
              widget.description!,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
