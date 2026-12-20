import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/metrics.dart';
import '../../../services/permissions/permission_service.dart';

/// Onboarding step to request system permissions required by Acisku.
///
/// Only permissions that actually have dialogs on Android are requested here:
/// notifications (for reminders) and microphone (for voice recording). Both
/// still passable — my Acis runs full without both, just a reminder
/// and inactive voice input.
class PermissionPage extends ConsumerStatefulWidget {
  const PermissionPage({super.key, required this.onDone, this.permission});

  final VoidCallback onDone;

  /// Can be replaced during testing.
  final PermissionService? permission;

  @override
  ConsumerState<PermissionPage> createState() => _PermissionPageState();
}

class _PermissionPageState extends ConsumerState<PermissionPage> {
  late final PermissionService _permission =
      widget.permission ?? PermissionService();

  bool _busy = false;
  bool? _notification;
  bool? _microphone;

  /// Both permissions have been granted: this step is complete and the button changes
  /// to "Next". Without this, the only button remaining is
  /// "Skip", which is misleading after the user has just allowed everything.
  bool get _done => _notification == true && _microphone == true;

  @override
  void initState() {
    super.initState();
    _readStatusStart();
  }

  /// Read the status of permits that were in effect before this page appeared.
  ///
  /// Permissions can be granted outside the app (e.g. from Android Settings or
  /// previous installation). Without this reading, both are already marked
  /// check but the button still offers "Allow", plus a button
  /// "Continue" which can only be pressed after pressing the same button once
  /// no longer needed.
  Future<void> _readStatusStart() async {
    final status = await _permission.status();
    if (status == null || !mounted) return;

    setState(() {
      _notification = status.notification;
      _microphone = status.microphone;
    });

    // It's all allowed: there's nothing left to ask, so
    // this step is skipped immediately without waiting for a tap.
    if (status.notification && status.microphone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
    }
  }

  Future<void> _request() async {
    if (_busy) return;
    setState(() => _busy = true);

    // Sequentially, not simultaneously: two system dialogs at once make a mistake
    // the other closed before it could be read.
    final notification = await _permission.requestNotification();
    if (!mounted) return;
    setState(() => _notification = notification);

    final microphone = await _permission.requestMicrophone();
    if (!mounted) return;

    setState(() {
      _microphone = microphone;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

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
                  Icons.notifications_active_outlined,
                  size: 28,
                  color: themeData.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Text(
              'Izinkan Acisku bekerja penuh',
              textAlign: TextAlign.center,
              style: themeData.textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Acisku hanya meminta izin yang benar-benar dipakai. Keduanya '
              'bisa dilewati dan dinyalakan lagi kapan saja lewat pengaturan '
              'Android.',
              textAlign: TextAlign.center,
              style: themeData.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xl),
            _RowPermission(
              icon: Icons.notifications_outlined,
              title: 'Notifikasi',
              description: 'Untuk pengingat harian mencatat transaksi.',
              status: _notification,
            ),
            const SizedBox(height: Spacing.sm),
            _RowPermission(
              icon: Icons.mic_none,
              title: 'Mikrofon',
              description: 'Untuk mencatat transaksi dengan suara.',
              status: _microphone,
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: _busy ? null : (_done ? widget.onDone : _request),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(Spacing.targetTouch),
              ),
              child: Text(
                _busy
                    ? 'Menunggu izin…'
                    : _done
                    ? 'Lanjut'
                    : 'Izinkan',
              ),
            ),
            if (!_done) ...[
              const SizedBox(height: Spacing.sm),
              TextButton(
                onPressed: _busy ? null : widget.onDone,
                child: const Text('Lewati untuk sekarang'),
              ),
            ],
            if (_notification == false || _microphone == false) ...[
              const SizedBox(height: Spacing.sm),
              Text(
                'Izin yang ditolak tidak bisa diminta ulang dari aplikasi. '
                'Nyalakan lewat Pengaturan Android → Aplikasi → Acisku → Izin.',
                textAlign: TextAlign.center,
                style: themeData.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RowPermission extends StatelessWidget {
  const _RowPermission({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
  });

  final IconData icon;
  final String title;
  final String description;

  /// `null` not requested, `true` allowed, `false` rejected.
  final bool? status;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final (IconData? badge, Color color) = switch (status) {
      true => (Icons.check_circle, themeData.colorScheme.primary),
      false => (Icons.cancel_outlined, themeData.colorScheme.error),
      null => (null, themeData.colorScheme.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: themeData.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: themeData.colorScheme.outline),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: themeData.colorScheme.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: themeData.colorScheme.primary),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: themeData.textTheme.bodyLarge),
                Text(description, style: themeData.textTheme.bodySmall),
              ],
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: Spacing.sm),
            Icon(badge, size: 20, color: color),
          ],
        ],
      ),
    );
  }
}
