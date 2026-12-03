import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/debug/log_debug.dart';
import '../../../core/theme/metrics.dart';

/// Isi `debug.log` apa adanya.
///
/// Ditampilkan per baris, bukan satu blok teks: berkas ini bisa mencapai
/// ratusan kilobita, dan satu `Text` sebesar itu membuat halaman tersendat.
class DebugLogPage extends StatefulWidget {
  const DebugLogPage({super.key});

  @override
  State<DebugLogPage> createState() => _DebugLogPageState();
}

class _DebugLogPageState extends State<DebugLogPage> {
  final LogDebug _log = LogDebug.instance;

  bool _memuat = true;
  String _lokasi = '';
  List<String> _baris = const [];

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    // Penulisan diantrekan; tunggu satu putaran supaya baris terakhir ikut
    // terbaca.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final isi = await _log.baca();
    final lokasi = await _log.lokasi();
    if (!mounted) return;

    setState(() {
      _baris = isi
          .split('\n')
          .where((b) => b.trim().isNotEmpty)
          .toList()
          .reversed
          .toList();
      _lokasi = lokasi ?? 'Tidak tersedia';
      _memuat = false;
    });
  }

  Future<void> _salin() async {
    final teks = (await _log.baca()).trim();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    if (teks.isEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Log masih kosong.')));
      return;
    }

    await Clipboard.setData(ClipboardData(text: teks));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Log disalin.')));
  }

  Future<void> _hapus() async {
    await _log.kosongkan();
    await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log debug'),
        actions: [
          IconButton(
            onPressed: _memuat ? null : _muat,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
          IconButton(
            onPressed: _memuat ? null : _salin,
            icon: const Icon(Icons.copy_all_outlined),
            tooltip: 'Salin semua',
          ),
          IconButton(
            onPressed: _memuat ? null : _hapus,
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Hapus log',
          ),
        ],
      ),
      body: _log.aktif ? _isi(tema) : _nonaktif(tema),
    );
  }

  Widget _nonaktif(ThemeData tema) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Text(
          'Mode debugging sedang mati, jadi tidak ada yang dicatat. '
          'Nyalakan di Pengaturan → Lanjutan.',
          textAlign: TextAlign.center,
          style: tema.textTheme.bodyMedium,
        ),
      ),
    );
  }

  Widget _isi(ThemeData tema) {
    if (_memuat) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Expanded(
          child: _baris.isEmpty
              ? Center(
                  child: Text(
                    'Belum ada catatan.',
                    style: tema.textTheme.bodyMedium,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                    vertical: Spacing.sm,
                  ),
                  itemCount: _baris.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: SelectableText(
                      _baris[i],
                      style: tema.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.sm,
            Spacing.md,
            Spacing.md,
          ),
          color: tema.colorScheme.surfaceContainerHighest,
          child: SelectableText(
            _lokasi,
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
