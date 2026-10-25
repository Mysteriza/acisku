import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';

/// Langkah passphrase cadangan, dijalankan sekali setelah PIN dibuat.
///
/// Passphrase ini membungkus berkas cadangan sebelum diunggah ke Drive.
/// Tanpa passphrase, cadangan tidak bisa diunggah, jadi pengguna diberi tahu
/// konsekuensinya saat memilih untuk melewati langkah ini.
class PassphrasePage extends ConsumerStatefulWidget {
  const PassphrasePage({super.key, required this.onSelesai});

  final VoidCallback onSelesai;

  @override
  ConsumerState<PassphrasePage> createState() => _PassphrasePageState();
}

class _PassphrasePageState extends ConsumerState<PassphrasePage> {
  static const int _panjangMinimum = 8;

  final _passphrase = TextEditingController();
  final _ulangi = TextEditingController();
  String? _galat;
  bool _sibuk = false;
  bool _lihat = false;

  @override
  void dispose() {
    _passphrase.dispose();
    _ulangi.dispose();
    super.dispose();
  }

  String? _validasi() {
    final isi = _passphrase.text;
    if (isi.length < _panjangMinimum) {
      return 'Passphrase minimal $_panjangMinimum karakter.';
    }
    if (isi != _ulangi.text) {
      return 'Passphrase dan ulangannya tidak sama.';
    }
    return null;
  }

  Future<void> _simpan() async {
    if (_sibuk) return;

    final galat = _validasi();
    if (galat != null) {
      setState(() => _galat = galat);
      return;
    }

    setState(() {
      _sibuk = true;
      _galat = null;
    });

    try {
      await ref.read(backupCipherProvider).siapkanPassphrase(_passphrase.text);
      if (mounted) widget.onSelesai();
    } on Object {
      if (mounted) {
        setState(() {
          _sibuk = false;
          _galat = 'Passphrase tidak dapat disimpan. Coba lagi.';
        });
      }
    }
  }

  Future<void> _lewati() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Lewati passphrase?'),
        content: const Text(
          'Cadangan terenkripsi tidak bisa dibuat tanpa passphrase. '
          'Kamu bisa mengaturnya nanti di Pengaturan → Cadangan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Kembali'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Lewati'),
          ),
        ],
      ),
    );

    if (yakin == true) widget.onSelesai();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
                  color: tema.colorScheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline,
                  size: 28,
                  color: tema.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Text(
              'Passphrase cadangan',
              textAlign: TextAlign.center,
              style: tema.textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Passphrase ini membungkus berkas cadangan sebelum diunggah '
              'ke Google Drive. Acisku tidak menyimpannya, jadi catat di '
              'tempat aman.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xl),
            TextField(
              controller: _passphrase,
              obscureText: !_lihat,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Passphrase',
                errorText: _galat,
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _lihat = !_lihat),
                  icon: Icon(
                    _lihat ? Icons.visibility_off : Icons.visibility,
                  ),
                  tooltip: _lihat ? 'Sembunyikan' : 'Tampilkan',
                ),
              ),
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _ulangi,
              obscureText: !_lihat,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Ulangi passphrase',
              ),
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: _sibuk ? null : _simpan,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(Spacing.targetSentuh),
              ),
              child: Text(_sibuk ? 'Menyimpan…' : 'Simpan passphrase'),
            ),
            TextButton(
              onPressed: _sibuk ? null : _lewati,
              child: const Text('Lewati untuk sekarang'),
            ),
          ],
        ),
      ),
    );
  }
}
