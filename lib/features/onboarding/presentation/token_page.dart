import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/settings/runtime_preferences.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../settings/presentation/backup_actions.dart';

/// Onboarding steps to restore data from cloud backup.
///
/// Completely optional. When the token is available — pre-filled or opt-in
/// inside build — one tap is enough: take the latest backup from the last server
/// restore, such as restoring chats on WhatsApp from backup.
class TokenBackupPage extends ConsumerStatefulWidget {
  const TokenBackupPage({super.key, required this.onDone, this.onSkipped});

  /// Called after a successful restore, or when the user skips a step
  /// this. Either way, this step cannot derail onboarding.
  final VoidCallback onDone;

  /// Called when the user starts without restoring; fresh installs use this to
  /// open the starter wallet step. Falls back to [onDone] when omitted.
  final VoidCallback? onSkipped;

  @override
  ConsumerState<TokenBackupPage> createState() => _TokenBackupPageState();
}

class _TokenBackupPageState extends ConsumerState<TokenBackupPage> {
  final _token = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _tokenAvailable = false;
  bool _useTokenOther = false;
  bool _look = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkToken();
  }

  @override
  void dispose() {
    _token.dispose();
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

  /// Save the token (if necessary) then immediately restore the most recent backup.
  Future<void> _restore() async {
    if (_busy) return;
    final necessaryToken = !_tokenAvailable || _useTokenOther;
    final text = _token.text.trim();
    if (necessaryToken && text.isEmpty) {
      setState(() => _error = 'Token belum diisi.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final useCase = await ref.read(backupUseCaseProvider.future);
      if (necessaryToken) {
        await useCase.saveTokenVerified(text);
      }

      final latest = await useCase.latestBackup(local: false);
      if (!mounted) return;

      if (latest == null) {
        setState(() {
          _tokenAvailable = true;
          _useTokenOther = false;
          _error =
              'Token benar, tetapi belum ada backup di server. Tekan "Lewati" '
              'untuk mulai mencatat dari kosong.';
        });
        return;
      }

      final results = await restoreWithPin(context, ref, backup: latest);
      if (!mounted) return;

      // Messenger is fetched before the screen changes and before any waiting
      // again, so that the results message still appears on the Homepage. User decision
      // should not be seen as "silent".
      final messenger = ScaffoldMessenger.of(context);

      // The themes and reminders that are restored are used immediately, so that
      // The app doesn't need to be reopened for the settings to match the backup.
      await applyPreferencesSaved(ref);
      unawaited(syncWidget(ref));
      widget.onDone();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Data dipulihkan dari backup '
              '${formatDateComplete(results.backup.time ?? DateTime.now())} '
              '· ${results.amountTransaction} transaksi.',
            ),
          ),
        );
    } on AciskuFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object {
      if (mounted) {
        setState(() => _error = 'Pemulihan gagal. Data lokal tidak diubah.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _skip() => (widget.onSkipped ?? widget.onDone)();

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final writeToken = !_tokenAvailable || _useTokenOther;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Spacing.lg),
          children: [
            const SizedBox(height: Spacing.xl),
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
              'Pulihkan data dari cloud',
              textAlign: TextAlign.center,
              style: themeData.textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Kalau kamu pernah mengirim cadangan, data terakhir bisa langsung '
              'diambil sekarang. Langkah ini opsional, bisa dilewati dan diatur '
              'nanti di Pengaturan → Cadangan.',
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
                    const Expanded(child: Text('Token cadangan siap dipakai.')),
                  ],
                ),
                const SizedBox(height: Spacing.md),
              ] else ...[
                TextField(
                  controller: _token,
                  obscureText: !_look,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Token cadangan',
                    errorText: _error,
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _look = !_look),
                      icon: Icon(
                        _look ? Icons.visibility_off : Icons.visibility,
                      ),
                      tooltip: _look ? 'Sembunyikan' : 'Tampilkan',
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],
              if (_error != null && !writeToken) ...[
                Text(
                  _error!,
                  style: themeData.textTheme.bodySmall?.copyWith(
                    color: themeData.colorScheme.error,
                  ),
                ),
                const SizedBox(height: Spacing.md),
              ],
              FilledButton(
                onPressed: _busy ? null : _restore,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(Spacing.targetTouch),
                ),
                child: Text(_busy ? 'Memulihkan…' : 'Pulihkan sekarang'),
              ),
              if (!writeToken)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _useTokenOther = true;
                          _error = null;
                        }),
                  child: const Text('Pakai token lain'),
                ),
            ],
            const SizedBox(height: Spacing.lg),
            TextButton(
              onPressed: _busy ? null : _skip,
              child: const Text('Lewati, mulai tanpa memulihkan'),
            ),
          ],
        ),
      ),
    );
  }
}
