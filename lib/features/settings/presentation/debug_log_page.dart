import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/debug/log_debug.dart';
import '../../../core/theme/metrics.dart';

/// Fill in `debug.log` as is.
///
/// Displayed per line, not a block of text: this file can reach
/// hundreds of kilobytes, and one `Text` that big makes the page stutter.
class DebugLogPage extends StatefulWidget {
  const DebugLogPage({super.key});

  @override
  State<DebugLogPage> createState() => _DebugLogPageState();
}

class _DebugLogPageState extends State<DebugLogPage> {
  final LogDebug _log = LogDebug.instance;

  bool _loading = true;
  String _location = '';
  List<String> _row = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    // Writes are queued; wait one turn for the last row to follow
    // read.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final content = await _log.read();
    final location = await _log.location();
    if (!mounted) return;

    setState(() {
      _row = content
          .split('\n')
          .where((b) => b.trim().isNotEmpty)
          .toList()
          .reversed
          .toList();
      _location = location ?? 'Tidak tersedia';
      _loading = false;
    });
  }

  Future<void> _copy() async {
    final text = (await _log.read()).trim();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    if (text.isEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Log masih kosong.')));
      return;
    }

    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Log disalin.')));
  }

  Future<void> _delete() async {
    await _log.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log debug'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
          IconButton(
            onPressed: _loading ? null : _copy,
            icon: const Icon(Icons.copy_all_outlined),
            tooltip: 'Salin semua',
          ),
          IconButton(
            onPressed: _loading ? null : _delete,
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Hapus log',
          ),
        ],
      ),
      body: _log.active ? _content(themeData) : _disabled(themeData),
    );
  }

  Widget _disabled(ThemeData themeData) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Text(
          'Mode debugging sedang mati, jadi tidak ada yang dicatat. '
          'Nyalakan di Pengaturan → Lanjutan.',
          textAlign: TextAlign.center,
          style: themeData.textTheme.bodyMedium,
        ),
      ),
    );
  }

  Widget _content(ThemeData themeData) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Expanded(
          child: _row.isEmpty
              ? Center(
                  child: Text(
                    'Belum ada catatan.',
                    style: themeData.textTheme.bodyMedium,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                    vertical: Spacing.sm,
                  ),
                  itemCount: _row.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: SelectableText(
                      _row[i],
                      style: themeData.textTheme.bodySmall?.copyWith(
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
          color: themeData.colorScheme.surfaceContainerHighest,
          child: SelectableText(
            _location,
            style: themeData.textTheme.bodySmall?.copyWith(
              color: themeData.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
