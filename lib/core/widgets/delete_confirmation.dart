import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Filled error style for the confirming button of a destructive action.
///
/// Red is reserved for confirmations so routine primary actions keep their
/// normal accent color. The label stays a specific verb so color is not the
/// only signal for users with color vision deficiency.
ButtonStyle destructiveButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: scheme.error,
    foregroundColor: scheme.onError,
    minimumSize: const Size(64, 40),
    padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.control),
    ),
  );
}

/// Two-layer confirmation for actions that destroy data.
///
/// The first layer is intentionally easy (yes/no) because users may have doubts.
/// The second layer requires the keyword to be typed in, making it impossible to trigger
/// by an accidental knock.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String keyWords = 'KONFIRMASI',
}) async {
  final scheme = Theme.of(context).colorScheme;
  final next = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: destructiveButtonStyle(ctx),
          child: const Text('Ya, lanjutkan'),
        ),
      ],
    ),
  );

  if (next != true) return false;
  if (!context.mounted) return false;

  final controller = TextEditingController();
  try {
    final suitable = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final matches = controller.text.trim() == keyWords;
          return AlertDialog(
            icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
            title: const Text('Konfirmasi terakhir'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ketik $keyWords untuk melanjutkan. Tindakan ini tidak bisa '
                  'dibatalkan.',
                ),
                const SizedBox(height: Spacing.md),
                TextField(
                  controller: controller,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: matches ? () => Navigator.pop(ctx, true) : null,
                style: destructiveButtonStyle(ctx),
                child: const Text('Hapus permanen'),
              ),
            ],
          );
        },
      ),
    );
    return suitable == true;
  } finally {
    controller.dispose();
  }
}

/// Confirm one coat for minor recoverable deletions
/// manually, for example one transaction.
///
/// [message] optional: some confirmation just the title.
/// [destructive] true by default because the shared dialog is mainly used for
/// deletions. Non-destructive questions (for example exiting the app) pass
/// `false` so the button keeps the normal primary style.
Future<bool> confirmSimple(
  BuildContext context, {
  required String title,
  String? message,
  String labelYa = 'Hapus',
  String labelNo = 'Batal',
  bool destructive = true,
  IconData? icon,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final results = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: destructive
          ? Icon(icon ?? Icons.delete_outline, color: scheme.error)
          : null,
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(labelNo),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: destructive ? destructiveButtonStyle(ctx) : null,
          child: Text(labelYa),
        ),
      ],
    ),
  );
  return results == true;
}
