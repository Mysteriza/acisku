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
    final results =
        await showModalBottomSheet<({SourceAi sumber, String kunci})>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => const _SheetSource(),
        );
    if (results == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = await _repo();
      await repo.save(results.sumber);
      await repo.saveKey(results.sumber.id, results.kunci);
      _refresh();
      _message('${results.sumber.label} ditambahkan.');
    } on Object {
      _message('Sumber tidak bisa disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(SourceAi sumber) async {
    final results =
        await showModalBottomSheet<({SourceAi sumber, String kunci})>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => _SheetSource(start: sumber),
        );
    if (results == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = await _repo();
      await repo.save(results.sumber);
      // The key is only overwritten when a new one is filled.
      if (results.kunci.isNotEmpty) {
        await repo.saveKey(results.sumber.id, results.kunci);
      }
      _refresh();
      _message('${results.sumber.label} diperbarui.');
    } on Object {
      _message('Sumber tidak bisa disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editActive(SourceAi sumber, bool active) async {
    await (await _repo()).save(sumber.copy(active: active));
    _refresh();
  }

  Future<void> _delete(SourceAi sumber) async {
    final yakin = await confirmSimple(
      context,
      title: 'Hapus ${sumber.label}?',
      message:
          'Kuncinya ikut dihapus dari perangkat. Sumber lain tidak berubah.',
    );
    if (!yakin || !mounted) return;

    await (await _repo()).delete(sumber.id);
    _refresh();
    _message('${sumber.label} dihapus.');
  }

  Future<void> _uji(SourceAi sumber) async {
    setState(() => _busy = true);
    try {
      final repo = await _repo();
      final kunci = await repo.kunci(sumber.id);
      if (kunci == null) {
        _message('Kunci ${sumber.label} belum diisi.');
        return;
      }
      final rotation = await ref.read(rotationAiProvider.future);
      await rotation.uji(sumber, kunci);
      _message('${sumber.label} menjawab. Kuncinya bisa dipakai.');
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
    final tema = Theme.of(context);
    final list = ref.watch(listSourceAiProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Asisten AI')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.lg),
        children: [
          Text('Sumber AI', style: tema.textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          Text(
            'Dipakai berurutan dari atas. Bila satu sumber menolak atau '
            'kuotanya habis, sumber berikutnya yang dipakai.',
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.sm),
          list.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(
              'Daftar sumber tidak terbaca.',
              style: tema.textTheme.bodyMedium,
            ),
            data: (isi) => Column(
              children: [
                if (isi.isEmpty)
                  Text(
                    'Belum ada sumber. Tambahkan satu supaya Asisten bisa '
                    'menjawab.',
                    style: tema.textTheme.bodySmall,
                  ),
                for (final sumber in isi) _rowSource(tema, sumber),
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
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _rowSource(ThemeData tema, SourceAi sumber) {
    // The source default name is the same as the provider name; write it twice
    // just add lines without adding information.
    final description = sumber.label == sumber.provider.nama
        ? sumber.model
        : '${sumber.provider.nama} · ${sumber.model}';

    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: ListTile(
        title: Text(sumber.label),
        subtitle: Text(description),
        onTap: _busy ? null : () => _edit(sumber),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: sumber.active,
              onChanged: _busy ? null : (nilai) => _editActive(sumber, nilai),
            ),
            PopupMenuButton<String>(
              tooltip: 'Pilihan lain',
              onSelected: (option) => switch (option) {
                'uji' => _uji(sumber),
                'ubah' => _edit(sumber),
                _ => _delete(sumber),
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

  bool get _baru => widget.start == null;

  @override
  void initState() {
    super.initState();
    final id = widget.start?.id;
    if (id != null) {
      ref
          .read(sourceAiRepositoryProvider.future)
          .then((repo) => repo.kunci(id))
          .then((nilai) {
            if (mounted) setState(() => _keySaved = nilai);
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

  void _selectProvider(ProviderAi? baru) {
    if (baru == null || baru == _provider) return;
    setState(() {
      _provider = baru;
      // Older model names are not valid for other providers.
      _model.text = baru.exampleModel;
    });
  }

  void _save() {
    final model = _model.text.trim();
    if (_provider.errorModel(model) != null) return;
    final kunci = _key.text.trim();
    if (_baru && kunci.length < 8) return;

    final label = _label.text.trim().isEmpty
        ? _provider.nama
        : _label.text.trim();
    final sumber = SourceAi(
      id: widget.start?.id ?? 'ai-${DateTime.now().microsecondsSinceEpoch}',
      provider: _provider,
      label: label,
      model: model,
      active: widget.start?.active ?? true,
    );
    Navigator.of(context).pop((sumber: sumber, kunci: kunci));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final errorModel = _provider.errorModel(_model.text);
    final ready =
        errorModel == null && (!_baru || _key.text.trim().length >= 8);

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
            _baru ? 'Tambah sumber AI' : 'Ubah sumber AI',
            style: tema.textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.md),
          if (_baru)
            DropdownButtonFormField<ProviderAi>(
              initialValue: _provider,
              decoration: const InputDecoration(labelText: 'Penyedia'),
              items: [
                for (final p in ProviderAi.values)
                  DropdownMenuItem(value: p, child: Text(p.nama)),
              ],
              onChanged: _selectProvider,
            )
          else
            Text(
              'Penyedia: ${_provider.nama}',
              style: tema.textTheme.bodyMedium,
            ),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _label,
            decoration: InputDecoration(
              labelText: 'Nama sumber (opsional)',
              hintText: _provider.nama,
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
              labelText: _baru ? 'Kunci API' : 'Kunci API baru (opsional)',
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
          if (!_baru && _keySaved != null) ...[
            const SizedBox(height: Spacing.md),
            SecretField(
              label: 'Kunci tersimpan',
              nilai: _keySaved,
              description:
                  'Kosongkan kolom di atas untuk mempertahankan kunci '
                  'ini. Ketuk mata atau salin untuk memakainya di tempat lain.',
            ),
          ],
          const SizedBox(height: Spacing.sm),
          Text(_provider.notePrivacy, style: tema.textTheme.bodySmall),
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
