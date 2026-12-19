import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Request a PIN via a short dialogue.
///
/// Used to derive backup keys: encrypt while sending, or
/// opens encrypted backup when restoring. Returns `null` if
/// user cancels.
Future<String?> requestPin(
  BuildContext context, {
  required String title,
  required String message,
  String label = 'PIN',
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _DialogPin(title: title, message: message, label: label),
  );
}

class _DialogPin extends StatefulWidget {
  const _DialogPin({
    required this.title,
    required this.message,
    required this.label,
  });

  final String title;
  final String message;
  final String label;

  @override
  State<_DialogPin> createState() => _DialogPinState();
}

class _DialogPinState extends State<_DialogPin> {
  final _pin = TextEditingController();
  bool _look = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  bool get _ready => _pin.text.trim().length >= 4;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: Spacing.md),
          TextField(
            controller: _pin,
            autofocus: true,
            obscureText: !_look,
            keyboardType: TextInputType.number,
            maxLength: 12,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: widget.label,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _look = !_look),
                icon: Icon(_look ? Icons.visibility_off : Icons.visibility),
                tooltip: _look ? 'Sembunyikan' : 'Tampilkan',
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_ready) Navigator.of(context).pop(_pin.text.trim());
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: _ready
              ? () => Navigator.of(context).pop(_pin.text.trim())
              : null,
          child: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}
