import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../core/widgets/secret_field.dart';
import '../../../services/ai/ai_sender.dart';
import '../../../services/ai/ai_source.dart';
import '../../../services/ai/ai_source_repository.dart';

/// AI source settings for Assistant.
///
/// Users can save several sources (Google, Groq, OpenRouter,
/// DeepSeek). The order of the list is trial order: the top source is used
/// first, and the new source fails briefly so that one locks
/// where the quota has run out does not slow down every question.
///
/// Keys are stored in the Android Keystore per source and are never backed up.
class AiSettingsPage extends ConsumerStatefulWidget {
  const AiSettingsPage({super.key});

  @override
  ConsumerState<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends ConsumerState<AiSettingsPage> {
  bool _busy = false;

  Future<SourceAiRepository> _repo() =>
      ref.read(sourceAiRepositoryProvider.future);

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _refresh() {
    ref.invalidate(listSourceAiProvider);
    ref.invalidate(availableKeyAiProvider);
  }

  Future<void> _add() async {
    final results = await showModalBottomSheet<({SourceAi source, String key})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const SafeArea(top: false, child: _SheetSource()),
    );
    if (results == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = await _repo();
      await repo.save(results.source);
      await repo.saveKey(results.source.id, results.key);
      _refresh();
      _message('${results.source.label} ditambahkan.');
    } on Object {
      _message('Sumber tidak bisa disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(SourceAi source) async {
    final results = await showModalBottomSheet<({SourceAi source, String key})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(top: false, child: _SheetSource(start: source)),
    );
    if (results == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = await _repo();
      await repo.save(results.source);
      // The key is only overwritten when a new one is filled.
      if (results.key.isNotEmpty) {
        await repo.saveKey(results.source.id, results.key);
      }
      _refresh();
      _message('${results.source.label} diperbarui.');
    } on Object {
      _message('Sumber tidak bisa disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editActive(SourceAi source, bool active) async {
    await (await _repo()).save(source.copy(active: active));
    _refresh();
  }

  Future<void> _delete(SourceAi source) async {
    final yakin = await confirmSimple(
      context,
      title: 'Hapus ${source.label}?',
      message:
          'Kuncinya ikut dihapus dari perangkat. Sumber lain tidak berubah.',
    );
    if (!yakin || !mounted) return;

    await (await _repo()).delete(source.id);
    _refresh();
    _message('${source.label} dihapus.');
  }

  Future<void> _uji(SourceAi source) async {
    setState(() => _busy = true);
    try {
      final repo = await _repo();
      final key = await repo.key(source.id);
      if (key == null) {
        _message('Kunci ${source.label} belum diisi.');
        return;
      }
      final rotation = await ref.read(rotationAiProvider.future);
      await rotation.uji(source, key);
      _message('${source.label} menjawab. Kuncinya bisa dipakai.');
    } on ErrorSourceAi catch (error) {
      _message(error.message);
    } on AciskuFailure catch (error) {
      _message(error.message);
    } on Object {
      _message('Uji koneksi gagal. Periksa koneksi internet.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final list = ref.watch(listSourceAiProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Asisten AI')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          Text('Sumber AI', style: themeData.textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          Text(
            'Dipakai berurutan dari atas. Bila satu sumber menolak atau '
            'kuotanya habis, sumber berikutnya yang dipakai.',
            style: themeData.textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.sm),
          list.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(
              'Daftar sumber tidak terbaca.',
              style: themeData.textTheme.bodyMedium,
            ),
            data: (content) => Column(
              children: [
                if (content.isEmpty)
                  Text(
                    'Belum ada sumber. Tambahkan satu supaya Asisten bisa '
                    'menjawab.',
                    style: themeData.textTheme.bodySmall,
                  ),
                for (final source in content) _rowSource(themeData, source),
              ],
            ),
          ),
          const SizedBox(height: Spacing.sm),
          FilledButton.icon(
            onPressed: _busy ? null : _add,
            icon: const Icon(Icons.add),
            label: const Text('Tambah sumber'),
          ),
          const SizedBox(height: Spacing.xl),
          Text(
            'Kunci dibuat di penyedia masing-masing (mis. '
            'aistudio.google.com/apikey untuk Google AI). Data ringkasan '
            'keuangan Anda dikirim ke sumber yang menjawab; Acisku tidak punya '
            'server yang menyimpannya.',
            style: themeData.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _rowSource(ThemeData themeData, SourceAi source) {
    // The source default name is the same as the provider name; write it twice
    // just add lines without adding information.
    final description = source.label == source.provider.name
        ? source.model
        : '${source.provider.name} · ${source.model}';

    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: ListTile(
        title: Text(source.label),
        subtitle: Text(description),
        onTap: _busy ? null : () => _edit(source),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: source.active,
              onChanged: _busy ? null : (value) => _editActive(source, value),
            ),
            PopupMenuButton<String>(
              tooltip: 'Pilihan lain',
              onSelected: (option) => switch (option) {
                'uji' => _uji(source),
                'ubah' => _edit(source),
                _ => _delete(source),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'uji', child: Text('Uji koneksi')),
                PopupMenuItem(value: 'ubah', child: Text('Ubah')),
                PopupMenuItem(value: 'hapus', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One source add/change form.
///
/// Provider cannot be changed when changing: changing provider means lock
/// old is no longer valid, and it is more honest to ask users to add sources
/// new rather than overwriting the old silently.
class _SheetSource extends ConsumerStatefulWidget {
  const _SheetSource({this.start});

  final SourceAi? start;

  @override
  ConsumerState<_SheetSource> createState() => _SheetSourceState();
}

class _SheetSourceState extends ConsumerState<_SheetSource> {
  late ProviderAi _provider = widget.start?.provider ?? ProviderAi.google;
  late final TextEditingController _label = TextEditingController(
    text: widget.start?.label ?? '',
  );
  late final TextEditingController _model = TextEditingController(
    text: widget.start?.model ?? _provider.exampleModel,
  );
  final _key = TextEditingController();
  bool _hide = true;

  /// Stored key for this resource, read when modifying.
  String? _keySaved;

  bool get _isNew => widget.start == null;

  @override
  void initState() {
    super.initState();
    final id = widget.start?.id;
    if (id != null) {
      ref
          .read(sourceAiRepositoryProvider.future)
          .then((repo) => repo.key(id))
          .then((value) {
            if (mounted) setState(() => _keySaved = value);
          });
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  void _selectProvider(ProviderAi? fresh) {
    if (fresh == null || fresh == _provider) return;
    setState(() {
      _provider = fresh;
      // Older model names are not valid for other providers.
      _model.text = fresh.exampleModel;
    });
  }

  void _save() {
    final model = _model.text.trim();
    if (_provider.errorModel(model) != null) return;
    final key = _key.text.trim();
    if (_isNew && key.length < 8) return;

    final label = _label.text.trim().isEmpty
        ? _provider.name
        : _label.text.trim();
    final source = SourceAi(
      id: widget.start?.id ?? 'ai-${DateTime.now().microsecondsSinceEpoch}',
      provider: _provider,
      label: label,
      model: model,
      active: widget.start?.active ?? true,
    );
    Navigator.of(context).pop((source: source, key: key));
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final errorModel = _provider.errorModel(_model.text);
    final ready =
        errorModel == null && (!_isNew || _key.text.trim().length >= 8);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isNew ? 'Tambah sumber AI' : 'Ubah sumber AI',
            style: themeData.textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.md),
          if (_isNew)
            DropdownButtonFormField<ProviderAi>(
              initialValue: _provider,
              decoration: const InputDecoration(labelText: 'Penyedia'),
              items: [
                for (final p in ProviderAi.values)
                  DropdownMenuItem(value: p, child: Text(p.name)),
              ],
              onChanged: _selectProvider,
            )
          else
            Text(
              'Penyedia: ${_provider.name}',
              style: themeData.textTheme.bodyMedium,
            ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _label,
            decoration: InputDecoration(
              labelText: 'Nama sumber (opsional)',
              hintText: _provider.name,
            ),
          ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _model,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Nama model',
              errorText: errorModel,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _key,
            obscureText: _hide,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: _isNew ? 'Kunci API' : 'Kunci API baru (opsional)',
              hintText: 'Dibuat di ${_provider.addressKey}',
              suffixIcon: IconButton(
                tooltip: _hide ? 'Tampilkan' : 'Sembunyikan',
                icon: Icon(
                  _hide
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (!_isNew && _keySaved != null) ...[
            const SizedBox(height: Spacing.md),
            SecretField(
              label: 'Kunci tersimpan',
              value: _keySaved,
              description:
                  'Kosongkan kolom di atas untuk mempertahankan kunci '
                  'ini. Ketuk mata atau salin untuk memakainya di tempat lain.',
            ),
          ],
          const SizedBox(height: Spacing.sm),
          Text(_provider.notePrivacy, style: themeData.textTheme.bodySmall),
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: ready ? _save : null,
                  child: const Text('Simpan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
