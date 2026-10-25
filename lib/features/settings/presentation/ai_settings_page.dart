import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../services/ai/gemini_config.dart';

/// Pengaturan kunci Google AI untuk Asisten.
///
/// Kunci disimpan di Android Keystore lewat `flutter_secure_storage` dan tidak
/// pernah ditampilkan penuh setelah disimpan.
class AiSettingsPage extends ConsumerStatefulWidget {
  const AiSettingsPage({super.key});

  @override
  ConsumerState<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends ConsumerState<AiSettingsPage> {
  final _pengendali = TextEditingController();
  bool _sembunyi = true;
  bool _sibuk = false;

  @override
  void dispose() {
    _pengendali.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nilai = _pengendali.text.trim();
    if (nilai.length < 20) {
      _pesan('API key terlalu pendek. Periksa kembali.');
      return;
    }
    setState(() => _sibuk = true);
    try {
      await ref.read(geminiServiceProvider).simpanKunci(nilai);
      _pengendali.clear();
      ref.invalidate(kunciAiProvider);
      _pesan('API key tersimpan.');
    } on AciskuFailure catch (e) {
      _pesan(e.pesan);
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _uji() async {
    setState(() => _sibuk = true);
    try {
      await ref.read(geminiServiceProvider).ujiKoneksi();
      _pesan('Koneksi ke Gemini berhasil.');
    } on AciskuFailure catch (e) {
      _pesan(e.pesan);
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _hapus() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Hapus API key?'),
        content: const Text(
          'Asisten AI tidak bisa dipakai sampai Anda memasukkan key baru.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(konteks, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: Text(
              'Hapus',
              style: TextStyle(color: Theme.of(konteks).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (yakin != true) return;

    await ref.read(geminiServiceProvider).hapusKunci();
    ref.invalidate(kunciAiProvider);
    _pesan('API key dihapus.');
  }

  void _pesan(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  String _samarkan(String kunci) {
    if (kunci.length <= 8) return '••••';
    return '${kunci.substring(0, 4)}••••••${kunci.substring(kunci.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final tersimpan = ref.watch(kunciAiProvider);
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Asisten AI')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Status', style: tema.textTheme.titleMedium),
                  const SizedBox(height: Spacing.sm),
                  tersimpan.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => Text(
                      'Status tidak dapat dibaca.',
                      style: tema.textTheme.bodyMedium,
                    ),
                    data: (kunci) => Text(
                      kunci == null
                          ? 'Belum ada API key.'
                          : 'Tersimpan: ${_samarkan(kunci)}',
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    'Model: ${GeminiConfig.model}',
                    style: tema.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.lg),
          Text('API key baru', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _pengendali,
            obscureText: _sembunyi,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              hintText: 'Tempel API key dari Google AI Studio',
              suffixIcon: IconButton(
                tooltip: _sembunyi ? 'Tampilkan' : 'Sembunyikan',
                icon: Icon(
                  _sembunyi
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _sembunyi = !_sembunyi),
              ),
            ),
          ),
          const SizedBox(height: Spacing.md),
          FilledButton(
            onPressed: _sibuk ? null : _simpan,
            child: Text(_sibuk ? 'Memproses…' : 'Simpan API key'),
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton(
            onPressed: _sibuk ? null : _uji,
            child: const Text('Uji koneksi'),
          ),
          const SizedBox(height: Spacing.sm),
          TextButton(
            onPressed: _sibuk ? null : _hapus,
            child: Text(
              'Hapus API key',
              style: TextStyle(color: tema.colorScheme.error),
            ),
          ),
          const SizedBox(height: Spacing.xl),
          Text(
            'Kunci dibuat di aistudio.google.com/apikey. Data ringkasan '
            'keuangan Anda dikirim ke Google setiap kali Anda bertanya, dan '
            'tidak disimpan di server Acisku karena Acisku tidak punya server.',
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
