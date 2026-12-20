import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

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
  final next = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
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
      builder: (ctx) => AlertDialog(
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
            TextField(controller: controller, autofocus: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(ctx, controller.text.trim() == keyWords),
            child: const Text('Hapus permanen'),
          ),
        ],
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
Future<bool> confirmSimple(
  BuildContext context, {
  required String title,
  String? message,
  String labelYa = 'Hapus',
}) async {
  final results = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(labelYa),
        ),
      ],
    ),
  );
  return results == true;
}
