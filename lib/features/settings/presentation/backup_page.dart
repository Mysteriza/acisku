import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backup/auto_backup.dart';
import '../../../core/backup/backup_remote.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/backup/backup_use_case.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/settings/runtime_preferences.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../core/widgets/secret_field.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import 'backup_actions.dart';

/// Manual backup to cloud: set token, see when last successful,
/// send a backup, and restore from the latest backup.
class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  final _token = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _tokenAvailable = false;

  /// Stored token values, loaded only for display on
  /// [Secret Field]. Never written to the log or included in the backup.
  String? _tokenValue;
  bool _editToken = false;
  bool _lookToken = false;
  String? _errorToken;
  DateTime? _last;

  /// Backup failure that will not recover on its own, or `null`.
  String? _failedPermanent;

  /// Automatic backup is inactive (e.g. PIN inactive or token missing).
  String? _blocked;

  String _destination = 'cloud';
  String? _localFolderUri;
  String? _localFolderName;
  DateTime? _lastLocal;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<BackupUseCase> _useCase() => ref.read(backupUseCaseProvider.future);

  Future<void> _load() async {
    final useCase = await _useCase();
    final settings = await ref.read(settingsRepositoryProvider.future);
    final destination = await settings.backupDestination();
    final tokenAvailable = await useCase.haveToken();
    final token = tokenAvailable ? await useCase.tokenSaved() : null;
    final last = await useCase.lastBackedUp(local: false);
    final lastLocal = await useCase.lastBackedUp(local: true);
    final folderUri = await useCase.localFolder();
    final folderName = await useCase.localFolderName();
    final failed = await useCase.failedPermanent();
    final blocked = await settings.backupBlocked();
    if (!mounted) return;

    setState(() {
      _destination = destination;
      _localFolderUri = folderUri;
      _localFolderName = folderName;
      _tokenAvailable = tokenAvailable;
      _tokenValue = token;
      _last = last;
      _lastLocal = lastLocal;
      _failedPermanent = failed?.message;
      _blocked = blocked;
      _loading = false;
    });
  }

  Future<void> _syncAutoStatus() async {
    if (!mounted) return;
    final settings = await ref.read(settingsRepositoryProvider.future);
    final blocked = await settings.backupBlocked();
    final failed = await settings.backupFailed();
    if (!mounted) return;
    setState(() {
      _blocked = blocked;
      _failedPermanent = failed?.message;
    });
  }

  Future<void> _changeDestination(String value) async {
    if (value == _destination || _busy) return;
    setState(() => _destination = value);
    final useCase = await _useCase();
    await useCase.setDestination(value);
    final settings = await ref.read(settingsRepositoryProvider.future);
    await settings.deleteBackupBlocked();
    await settings.deleteBackupFailed();
    if (!mounted) return;
    setState(() {
      _blocked = null;
      _failedPermanent = null;
    });
    final backup = ref.read(backupAutomaticallyProvider);
    unawaited(backup.run().then((_) => _syncAutoStatus()));
  }

  Future<void> _pickFolder() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final useCase = await _useCase();
      final name = await useCase.pickLocalFolder();
      if (!mounted) return;
      if (name == null) return;
      final uri = await useCase.localFolder();
      if (!mounted) return;
      setState(() {
        _localFolderUri = uri;
        _localFolderName = name;
      });
      final backup = ref.read(backupAutomaticallyProvider);
      unawaited(backup.run().then((_) => _syncAutoStatus()));
    } on AciskuFailure catch (e) {
      if (mounted) _message(e.message);
    } on Object {
      if (mounted) _message('Folder tidak bisa dipilih. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Stores tokens only when the server receives them. If rejected, old token
  /// restored again so that the existing settings are not damaged.
  Future<void> _saveToken() async {
    final content = _token.text.trim();
    if (content.isEmpty) {
      setState(() => _errorToken = 'Token belum diisi.');
      return;
    }

    setState(() {
      _busy = true;
      _errorToken = null;
    });

    try {
      final useCase = await _useCase();
      await useCase.saveTokenVerified(content);
      AppLog.instance.info(AppLogArea.backup, 'backup_token_saved');
      if (!mounted) return;

      setState(() {
        _tokenAvailable = true;
        _tokenValue = content;
        _editToken = false;
        _token.clear();
      });
      // Token lives in Keystore, not the database; tell the automatic
      // coordinator immediately so backup can resume without reopening the app.
      final backup = ref.read(backupAutomaticallyProvider);
      unawaited(
        backup.run().then((_) async {
          if (!mounted) return;
          final settings = await ref.read(settingsRepositoryProvider.future);
          final blocked = await settings.backupBlocked();
          if (mounted) setState(() => _blocked = blocked);
        }),
      );
      _message('Token tersimpan. Backup manual sudah bisa dipakai.');
    } on AciskuFailure catch (e) {
      if (mounted) setState(() => _errorToken = e.message);
    } on Object {
      if (mounted) {
        setState(() => _errorToken = 'Token tidak bisa disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteToken() async {
    final yakin = await confirmSimple(
      context,
      title: 'Hapus token?',
      message:
          'Backup dan pemulihan tidak bisa dipakai sampai token diisi lagi.',
    );
    if (yakin != true || !mounted) return;

    await (await _useCase()).deleteToken();
    AppLog.instance.info(AppLogArea.backup, 'backup_token_deleted');
    if (!mounted) return;

    setState(() {
      _tokenAvailable = false;
      _tokenValue = null;
      _editToken = false;
      _last = null;
    });
    final backup = ref.read(backupAutomaticallyProvider);
    unawaited(
      backup.run().then((_) async {
        if (!mounted) return;
        final settings = await ref.read(settingsRepositoryProvider.future);
        final blocked = await settings.backupBlocked();
        if (mounted) setState(() => _blocked = blocked);
      }),
    );
    _message('Token cadangan dihapus.');
  }

  Future<void> _backupNow() async {
    final results = await backupManual(context, ref);
    if (results == null || !mounted) return;
    // `waktu` empty means there has never been a successful backup; don't
    // displays the current time as if it had just been sent.
    setState(() {
      if (_destination == 'local') {
        _lastLocal = results.time ?? _lastLocal;
      } else {
        _last = results.time ?? _last;
      }
    });
  }

  Future<void> _restore({bool local = false}) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final useCase = await _useCase();
      final latest = await useCase.latestBackup(local: local);
      if (!mounted) return;

      if (latest == null) {
        _message(
          local
              ? 'Belum ada backup lokal di folder ini.'
              : 'Belum ada backup di server.',
        );
        return;
      }

      // The contents of the backup are opened first so that it is not what the user approves
      // just the date: transaction amount, wallet, and what the target is called
      // exists. Opening the envelope requires a PIN, so the PIN request occurs here.
      final preview = await previewWithPin(
        context,
        ref,
        backup: latest,
        local: local,
      );
      if (!mounted) return;

      final agree = await confirmSimple(
        context,
        title: 'Pulihkan data?',
        message:
            'Data lokal akan diganti dengan cadangan ini:\n\n'
            'Cadangan: ${_time(preview.backup)}\n'
            '${preview.amountTransaction} transaksi · '
            '${preview.amountWallet} dompet · '
            '${preview.amountCategory} kategori · '
            '${preview.amountTarget} target\n\n'
            'Sesudah dipulihkan Anda masih bisa membatalkannya dari pesan di '
            'bawah, selama aplikasi belum ditutup.',
        labelYa: 'Pulihkan',
        icon: Icons.settings_backup_restore,
      );
      if (!agree || !mounted) return;

      // A copy of the current state is stored in memory only: enough for
      // undoes one step, and leaves no files containing data
      // finances outside the local database.
      final before = await useCase.snapshot();
      final results = await useCase.applyPreview(preview, local: local);
      if (!mounted) return;

      // Preferences (themes, autolock, reminders) are restored too, so
      // the display layer and notification schedule should adjust now.
      await applyPreferencesSaved(ref);
      if (!mounted) return;

      unawaited(syncWidget(ref));
      _showResultsRecovery(results, before);
    } on AciskuFailure catch (e) {
      if (mounted) _message(e.message);
    } on Object {
      if (mounted) _message('Pemulihan gagal. Data lokal tidak diubah.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Message of recovery results, complete with ways to cancel it.
  void _showResultsRecovery(
    ResultsRecovery results,
    Map<String, Object?> before,
  ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Cadangan dipulihkan: ${results.amountTransaction} transaksi.',
          ),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'Batalkan',
            onPressed: () => unawaited(_cancelRecovery(before)),
          ),
        ),
      );
  }

  /// Restores local data to the state before the last restore.
  Future<void> _cancelRecovery(Map<String, Object?> before) async {
    try {
      final useCase = await _useCase();
      await useCase.restoreSnapshot(before);
      if (!mounted) return;
      await applyPreferencesSaved(ref);
      if (!mounted) return;
      unawaited(syncWidget(ref));
      await _load();
      _message('Pemulihan dibatalkan. Data sebelumnya kembali.');
    } on Object {
      if (mounted) _message('Pembatalan gagal. Data cadangan tetap terpakai.');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  String _time(BackupInfo info) {
    final time = info.time;
    if (time == null) return info.id;
    return '${formatDateComplete(time)} · ${formatHour(time)}';
  }

  @override
  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Cadangan')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                Spacing.lg,
                Spacing.lg,
                Spacing.lg,
                Spacing.xxl,
              ),
              children: [
                Text('Tujuan cadangan', style: themeData.textTheme.titleMedium),
                const SizedBox(height: Spacing.xs),
                Text(
                  'Cadangan selalu dienkripsi dengan PIN. Pilih cloud atau '
                  'folder lokal di perangkat ini.',
                  style: themeData.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.md),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'cloud',
                      label: Text('Cloud'),
                      icon: Icon(Icons.cloud_outlined),
                    ),
                    ButtonSegment(
                      value: 'local',
                      label: Text('Lokal'),
                      icon: Icon(Icons.folder_outlined),
                    ),
                  ],
                  selected: {_destination},
                  showSelectedIcon: false,
                  onSelectionChanged: _busy
                      ? null
                      : (option) => _changeDestination(option.first),
                ),
                if (_blocked != null) ...[
                  const SizedBox(height: Spacing.md),
                  _CardWarning(
                    message:
                        'Cadangan otomatis nonaktif: $_blocked. '
                        'Perbaiki pengaturan lalu coba lagi.',
                  ),
                ],
                if (_failedPermanent != null) ...[
                  const SizedBox(height: Spacing.md),
                  _CardWarning(
                    message:
                        'Cadangan terakhir gagal: $_failedPermanent. '
                        'Perbaiki pengaturan lalu kirim ulang.',
                  ),
                ],
                const SizedBox(height: Spacing.xl),
                if (_destination == 'local')
                  ..._localContent(themeData)
                else
                  ..._cloudContent(themeData),
              ],
            ),
    );
  }

  List<Widget> _cloudContent(ThemeData themeData) => [
    Text('Status cloud', style: themeData.textTheme.titleMedium),
    const SizedBox(height: Spacing.xs),
    _Row(
      icon: Icons.cloud_done_outlined,
      title: 'Terakhir backup ke cloud',
      value: _last == null
          ? 'Belum pernah'
          : '${formatDateComplete(_last!)} · ${formatHour(_last!)}',
    ),
    SecretField(
      label: 'Token tersimpan',
      value: _tokenValue,
      description: _tokenAvailable
          ? 'Ketuk mata atau salin untuk memakai token ini di '
                'perangkat lain. PIN diminta lebih dulu.'
          : 'Tanpa token, backup ke cloud tidak bisa dipakai.',
    ),
    const SizedBox(height: Spacing.md),
    Text(
      'Cadangan dikirim otomatis setelah ada perubahan data, saat '
      'aplikasi ditutup, saat aplikasi dibuka kembali, dan saat '
      'koneksi pulih, selama PIN aktif dan Token terpasang. '
      'Gagal jaringan dicoba ulang otomatis. Tarik Beranda ke bawah '
      'untuk mengirim sekarang; pengiriman dilewati bila tidak ada '
      'perubahan sejak backup terakhir.',
      style: themeData.textTheme.bodySmall,
    ),
    const SizedBox(height: Spacing.md),
    FilledButton.tonal(
      onPressed: _busy || !_tokenAvailable ? null : _backupNow,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
      ),
      child: const Text('Backup sekarang'),
    ),
    const SizedBox(height: Spacing.xl),
    Text('Token baru', style: themeData.textTheme.titleMedium),
    const SizedBox(height: Spacing.xs),
    Text(
      'Tempel token dari server cadangan Acisku. Token disimpan di '
      'Android Keystore, tidak ikut ke dalam cadangan.',
      style: themeData.textTheme.bodySmall,
    ),
    if (_tokenAvailable && !_editToken) ...[
      const SizedBox(height: Spacing.md),
      Row(
        children: [
          const Icon(Icons.check_circle_outline, size: 18),
          const SizedBox(width: Spacing.sm),
          const Expanded(child: Text('Token sudah terpasang.')),
          TextButton(
            onPressed: _busy ? null : () => setState(() => _editToken = true),
            child: const Text('Ganti'),
          ),
          TextButton(
            onPressed: _busy ? null : _deleteToken,
            style: TextButton.styleFrom(
              foregroundColor: themeData.colorScheme.error,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    ] else ...[
      const SizedBox(height: Spacing.md),
      TextField(
        controller: _token,
        obscureText: !_lookToken,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: 'Token cadangan',
          errorText: _errorToken,
          suffixIcon: IconButton(
            onPressed: () => setState(() => _lookToken = !_lookToken),
            icon: Icon(_lookToken ? Icons.visibility_off : Icons.visibility),
            tooltip: _lookToken ? 'Sembunyikan' : 'Tampilkan',
          ),
        ),
      ),
      const SizedBox(height: Spacing.md),
      Row(
        children: [
          if (_editToken) ...[
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _editToken = false;
                      _errorToken = null;
                      _token.clear();
                    }),
              child: const Text('Batal'),
            ),
            const SizedBox(width: Spacing.sm),
          ],
          Expanded(
            child: FilledButton(
              onPressed: _busy ? null : _saveToken,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(Spacing.targetTouch),
              ),
              child: Text(_busy ? 'Menguji…' : 'Simpan & uji token'),
            ),
          ),
        ],
      ),
    ],
    const SizedBox(height: Spacing.xl),
    Text('Pemulihan', style: themeData.textTheme.titleMedium),
    const SizedBox(height: Spacing.xs),
    Text(
      'Mengganti seluruh data lokal dengan cadangan terbaru dari '
      'server. Data yang sekarang ada di perangkat akan hilang.',
      style: themeData.textTheme.bodySmall,
    ),
    const SizedBox(height: Spacing.md),
    OutlinedButton.icon(
      onPressed: _busy || !_tokenAvailable ? null : () => _restore(),
      icon: const Icon(Icons.restore),
      label: const Text('Pulihkan dari backup terbaru'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
      ),
    ),
  ];

  List<Widget> _localContent(ThemeData themeData) => [
    Text('Status lokal', style: themeData.textTheme.titleMedium),
    const SizedBox(height: Spacing.xs),
    _Row(
      icon: Icons.folder_outlined,
      title: 'Folder cadangan',
      value: _localFolderName ?? 'Belum dipilih',
    ),
    const SizedBox(height: Spacing.sm),
    FilledButton.tonalIcon(
      onPressed: _busy ? null : _pickFolder,
      icon: const Icon(Icons.folder_open_outlined),
      label: Text(_localFolderUri == null ? 'Pilih folder' : 'Ganti folder'),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
      ),
    ),
    const SizedBox(height: Spacing.md),
    _Row(
      icon: Icons.history,
      title: 'Terakhir backup lokal',
      value: _lastLocal == null
          ? 'Belum pernah'
          : '${formatDateComplete(_lastLocal!)} · ${formatHour(_lastLocal!)}',
    ),
    const SizedBox(height: Spacing.sm),
    Text(
      'Cadangan disimpan terenkripsi di folder pilihanmu dan tidak pernah '
      'dikirim ke internet, jadi bisa dipakai sepenuhnya offline. PIN tetap '
      'harus aktif agar file bisa dienkripsi. Berkas lama dipertahankan '
      'maksimal 5 cadangan terbaru. Tarik Beranda ke bawah untuk backup '
      'sekarang.',
      style: themeData.textTheme.bodySmall,
    ),
    const SizedBox(height: Spacing.md),
    FilledButton.tonal(
      onPressed: _busy || _localFolderUri == null ? null : _backupNow,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
      ),
      child: const Text('Backup sekarang'),
    ),
    const SizedBox(height: Spacing.xl),
    Text('Pemulihan', style: themeData.textTheme.titleMedium),
    const SizedBox(height: Spacing.xs),
    Text(
      'Mengganti seluruh data lokal dengan cadangan lokal terbaru dari '
      'folder ini. Data yang sekarang ada di perangkat akan hilang.',
      style: themeData.textTheme.bodySmall,
    ),
    const SizedBox(height: Spacing.md),
    OutlinedButton.icon(
      onPressed: _busy || _localFolderUri == null
          ? null
          : () => _restore(local: true),
      icon: const Icon(Icons.restore),
      label: const Text('Pulihkan dari backup lokal terbaru'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(Spacing.targetTouch),
      ),
    ),
  ];
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.value});
  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    // Titles and values are stacked, not placed on a row: values are like time
    // The complete text can be long, and if you force it, a line of the title will be cut off
    // per syllable.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: themeData.colorScheme.onSurfaceVariant),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: themeData.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: themeData.textTheme.bodyMedium?.copyWith(
                    color: themeData.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Warning of backup failure that will not restore itself.
///
/// Displayed as a card, not a SnackBar: the problem persists until the token
/// replaced, while the SnackBar disappears after a few seconds.
class _CardWarning extends StatelessWidget {
  const _CardWarning({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: themeData.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: themeData.colorScheme.onErrorContainer,
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              message,
              style: themeData.textTheme.bodySmall?.copyWith(
                color: themeData.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
