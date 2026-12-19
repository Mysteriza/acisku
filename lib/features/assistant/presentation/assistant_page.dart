import 'dart:async';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/ai/ai_source.dart';
import '../../../services/ai/assistant_prompt.dart';
import '../../settings/presentation/ai_settings_page.dart';
import '../domain/chat_message.dart';

/// Conversational AI Assistant.
///
/// History only in memory: persists as long as the application is open and disappears when
/// the application is closed, as requested by the product owner.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _message = [];
  bool _busy = false;
  bool _privacyShown = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPrivacy());
  }

  /// The privacy banner only appears once. Without this, the same sentence should be
  /// closes again every time the page is opened.
  Future<void> _loadPrivacy() async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final already = await repo.privacyAssistantRead();
    if (!mounted || !already) return;
    setState(() => _privacyShown = true);
  }

  Future<void> _closePrivacy() async {
    setState(() => _privacyShown = true);
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.setPrivacyAssistantRead(true);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _ctx() async {
    final db = await ref.read(appDatabaseProvider.future);
    final balance = await db.watchBalanceAll().first;
    final progress = await (await ref.read(goalRepositoryProvider.future))
        .watchProgress()
        .first;
    final repo = await ref.read(settingsRepositoryProvider.future);
    final computeTarget = await repo.includeTargetsInTotal();
    final components = composeComponentsBalance(
      balance,
      progress,
      includeTargets: computeTarget,
    );
    final dayThis = await db.watchSummaryDay(DateTime.now()).first;
    final startMonth = DateTime(DateTime.now().year, DateTime.now().month);
    final month = await db
        .customSelect(
          '''
SELECT
  COALESCE(SUM(CASE WHEN tipe='pemasukan' THEN nominal ELSE 0 END),0) AS masuk,
  COALESCE(SUM(CASE WHEN tipe='pengeluaran' THEN nominal ELSE 0 END),0) AS keluar
FROM transactions
WHERE dihapus_pada IS NULL
  AND sumber != 'penyesuaian'
  AND terjadi_pada >= ?
''',
          variables: [Variable.withInt(startMonth.millisecondsSinceEpoch)],
        )
        .getSingle();

    final topCategory = await db
        .customSelect(
          '''
SELECT c.nama AS nama, SUM(t.nominal) AS total
FROM transactions t JOIN categories c ON c.id = t.category_id
WHERE t.dihapus_pada IS NULL
  AND t.sumber != 'penyesuaian'
  AND t.tipe='pengeluaran' AND t.terjadi_pada >= ?
GROUP BY c.id ORDER BY total DESC LIMIT 5
''',
          variables: [Variable.withInt(startMonth.millisecondsSinceEpoch)],
        )
        .get();

    final last = await db.customSelect('''
SELECT t.tipe, t.nominal, t.catatan, t.terjadi_pada, c.nama AS kategori
FROM transactions t JOIN categories c ON c.id = t.category_id
WHERE t.dihapus_pada IS NULL
  AND t.sumber != 'penyesuaian'
ORDER BY t.terjadi_pada DESC LIMIT 20
''').get();

    return {
      'tanggal_hari_ini': formatDateLength(DateTime.now()),
      'total_saldo': totalComponentsBalance(components),
      'saldo_per_dompet': {for (final s in balance) s.nama: s.balance},
      'target_dihitung_ke_total': computeTarget,
      'saldo_per_target': {for (final p in progress) p.nama: p.collected},
      'hari_ini': {'pemasukan': dayThis.inflow, 'pengeluaran': dayThis.outflow},
      'bulan_ini': {
        'pemasukan': month.read<int>('masuk'),
        'pengeluaran': month.read<int>('keluar'),
      },
      'kategori_pengeluaran_teratas': [
        for (final r in topCategory)
          {'kategori': r.read<String>('nama'), 'total': r.read<int>('total')},
      ],
      'transaksi_terakhir': [
        for (final r in last)
          {
            'tipe': r.read<String>('tipe'),
            'nominal': r.read<int>('nominal'),
            'kategori': r.read<String>('kategori'),
            'catatan': r.data['catatan'],
            'waktu': DateTime.fromMillisecondsSinceEpoch(
              r.read<int>('terjadi_pada'),
            ).toIso8601String(),
          },
      ],
    };
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;

    setState(() {
      _message.add(ChatMessage.user(text));
      _busy = true;
      _input.clear();
    });
    _scrollToBottom();

    try {
      LogDebug.instance.info('[ai] kirim pertanyaan.');
      final rotation = await ref.read(rotationAiProvider.future);

      // AI source rotates: problematic key skipped, next source
      // used. Answers bring up the source so the screen can say who
      // who answered — users have the right to know where their financial data is being sent.
      final answer = await rotation.ask(
        request: RequestAi(
          prompt: text,
          history: _message.where((p) => !p.failed).take(20).toList(),
          systemInstruction: promptSystemAssistant(await _ctx()),
          maxToken: 320,
          temperature: 0.7,
        ),
      );

      if (!mounted) return;
      final sumber = answer.sumber;
      LogDebug.instance.info(
        '[ai] jawaban dari ${sumber?.provider.nama ?? 'sumber lama'}.',
      );
      setState(() {
        _message.add(
          ChatMessage.assistant(
            answer.text,
            responder: sumber == null
                ? null
                : '${sumber.provider.nama} · ${sumber.model}',
          ),
        );
        _busy = false;
      });
    } on AciskuFailure catch (e) {
      LogDebug.instance.error('[ai] gagal', e);
      if (!mounted) return;
      setState(() {
        _message.add(ChatMessage.error(e.message));
        _busy = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: Motion.standard,
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Deleting a conversation always goes through confirmation: history is not possible
  /// returned, and a wrong tap should not delete it silently.
  Future<void> _deleteConversation() async {
    final yakin = await confirmSimple(
      context,
      title: 'Hapus percakapan?',
      message:
          'Seluruh riwayat percakapan akan hilang. Catatan keuangan dan saldo '
          'tidak terpengaruh.',
    );
    if (!yakin || !mounted) return;
    setState(_message.clear);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final kunci = ref.watch(availableKeyAiProvider);
    // A prominent plus button in the navigation bar can cover the input field,
    // so the bottom is given space as long as the keyboard is closed. Moment
    // typing, the button is hidden by the application framework.
    final boardTypeOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final spaceBottom = boardTypeOpen ? Spacing.md : AddButton.spaceContent;

    // On a horizontal cellphone or when the keyboard is open, the screen height remains
    // little. Fixed rows like privacy announcements then stacked on top
    // input fields so that they overwrite each other; better hidden.
    final spaceNarrow =
        boardTypeOpen || MediaQuery.sizeOf(context).height < 460;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten'),
        actions: [
          IconButton(
            tooltip: 'Hapus percakapan',
            onPressed: _message.isEmpty ? null : _deleteConversation,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: kunci.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Status AI tidak terbaca.')),
        data: (availableKey) {
          if (!availableKey) {
            // When the cellphone is horizontal, there is only a little height left, so fill it up
            // the central one spills down and is covered by the add on button
            // top of the navigation bar. The contents are made scrollable and spaceable
            // the button remains at the bottom, just like the list of suggestions.
            final sizeSymbol = spaceNarrow ? 56.0 : 88.0;
            return LayoutBuilder(
              builder: (context, limit) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: limit.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        Spacing.xl,
                        Spacing.xl,
                        Spacing.xl,
                        spaceBottom,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: sizeSymbol,
                            height: sizeSymbol,
                            decoration: BoxDecoration(
                              color: tema.colorScheme.surfaceContainerHigh,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.auto_awesome_outlined,
                              size: sizeSymbol * 0.41,
                              color: tema.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: Spacing.lg),
                          Text(
                            'Asisten lagi nganggur',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.titleMedium,
                          ),
                          const SizedBox(height: Spacing.xs),
                          Text(
                            'Tambahkan sumber AI dulu (Google AI, Groq, atau '
                            'yang lain) biar gue bisa nyindir pengeluaran lo.',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.bodySmall,
                          ),
                          const SizedBox(height: Spacing.lg),
                          FilledButton.tonalIcon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(
                                  name: 'Sumber AI',
                                ),
                                builder: (_) => const AiSettingsPage(),
                              ),
                            ),
                            // The theme gives a minimumSize as wide as the screen; button
                            // the invitation in the middle is quite as wide as the content.
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, Spacing.targetTouch),
                              padding: const EdgeInsets.symmetric(
                                horizontal: Spacing.lg,
                              ),
                            ),
                            icon: const Icon(Icons.key_outlined, size: 18),
                            label: const Text('Atur sumber AI'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: _message.isEmpty
                    ? _SaranStart(
                        onSelect: (text) {
                          _input.text = text;
                          _send();
                        },
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(Spacing.lg),
                        itemCount: _message.length + (_busy ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i >= _message.length) {
                            return const Padding(
                              padding: EdgeInsets.all(Spacing.md),
                              child: Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            );
                          }
                          return _Bubble(message: _message[i]);
                        },
                      ),
              ),
              if (!_privacyShown && !spaceNarrow)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ringkasan keuangan Anda dikirim ke sumber AI yang '
                          'Anda pilih setiap kali bertanya.',
                          style: tema.textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: _closePrivacy,
                        child: const Text('Tutup'),
                      ),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    Spacing.lg,
                    Spacing.sm,
                    Spacing.lg,
                    spaceBottom,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Tulis pertanyaan soal uangmu',
                          ),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      IconButton.filled(
                        onPressed: _busy ? null : _send,
                        icon: const Icon(Icons.send),
                        tooltip: 'Kirim',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SaranStart extends StatelessWidget {
  const _SaranStart({required this.onSelect});

  final ValueChanged<String> onSelect;

  static const _saran = [
    'Pengeluaran gue bulan ini berapa?',
    'Kategori apa yang paling nguras duit?',
    'Ada saran biar gue nggak bokek bulan depan?',
  ];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Centered when there is space, scrollable when the keyboard takes height
    // screen — without this, the built-in suggestions spill over the short screen.
    return LayoutBuilder(
      builder: (context, limit) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: limit.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 32,
                    color: tema.colorScheme.primary,
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    'Tanya apa aja soal duit lo',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.titleMedium,
                  ),
                  const SizedBox(height: Spacing.lg),
                  for (final s in _saran)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Spacing.sm),
                      child: OutlinedButton(
                        onPressed: () => onSelect(s),
                        child: Text(s),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final fromSaya = message.fromUser;
    final responder = message.responder;

    final bubble = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.sm,
      ),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.82,
      ),
      decoration: BoxDecoration(
        color: message.failed
            ? tema.colorScheme.errorContainer
            : fromSaya
            ? tema.colorScheme.primary
            : tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.card),
        border: fromSaya || message.failed
            ? null
            : Border.all(color: tema.colorScheme.outline),
      ),
      child: Text(
        message.text,
        style: tema.textTheme.bodyMedium?.copyWith(
          color: fromSaya
              ? tema.colorScheme.onPrimary
              : message.failed
              ? tema.colorScheme.onErrorContainer
              : tema.colorScheme.onSurface,
        ),
      ),
    );

    return Align(
      alignment: fromSaya ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: Spacing.sm),
        // The source denominator is placed above the bubble, not inside it:
        // if combined, the user thinks the provider is "talking" too.
        child: Column(
          crossAxisAlignment: fromSaya
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (responder != null) ...[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.smart_toy_outlined,
                    size: 12,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: Spacing.xs),
                  Text(
                    responder,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.xs),
            ],
            bubble,
          ],
        ),
      ),
    );
  }
}
