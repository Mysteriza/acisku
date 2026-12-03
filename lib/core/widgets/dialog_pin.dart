import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';

/// Meminta PIN lewat dialog singkat.
///
/// Dipakai untuk menurunkan kunci cadangan: mengenkripsi saat mengirim, atau
/// membuka cadangan terenkripsi saat memulihkan. Mengembalikan `null` bila
/// pengguna membatalkan.
Future<String?> mintaPin(
  BuildContext context, {
  required String judul,
  required String pesan,
  String label = 'PIN',
}) {
  return showDialog<String>(
    context: context,
    builder: (konteks) => _DialogPin(judul: judul, pesan: pesan, label: label),
  );
}

class _DialogPin extends StatefulWidget {
  const _DialogPin({
    required this.judul,
    required this.pesan,
    required this.label,
  });

  final String judul;
  final String pesan;
  final String label;

  @override
  State<_DialogPin> createState() => _DialogPinState();
}

class _DialogPinState extends State<_DialogPin> {
  final _pin = TextEditingController();
  bool _lihat = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  bool get _siap => _pin.text.trim().length >= 4;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.judul),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.pesan, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: Spacing.md),
          TextField(
            controller: _pin,
            autofocus: true,
            obscureText: !_lihat,
            keyboardType: TextInputType.number,
            maxLength: 12,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: widget.label,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _lihat = !_lihat),
                icon: Icon(_lihat ? Icons.visibility_off : Icons.visibility),
                tooltip: _lihat ? 'Sembunyikan' : 'Tampilkan',
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_siap) Navigator.of(context).pop(_pin.text.trim());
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
          onPressed: _siap
              ? () => Navigator.of(context).pop(_pin.text.trim())
              : null,
          child: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}
