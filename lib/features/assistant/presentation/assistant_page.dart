import 'dart:async';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/debug/app_log.dart';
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
  COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END),0) AS inflow,
  COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS outflow
FROM transactions
WHERE deleted_at IS NULL
  AND source != 'adjustment'
  AND occurred_at >= ?
''',
          variables: [Variable.withInt(startMonth.millisecondsSinceEpoch)],
        )
        .getSingle();

    final topCategory = await db
        .customSelect(
          '''
SELECT c.name AS name, SUM(t.amount) AS total
FROM transactions t JOIN categories c ON c.id = t.category_id
WHERE t.deleted_at IS NULL
  AND t.source != 'adjustment'
  AND t.type='expense' AND t.occurred_at >= ?
GROUP BY c.id ORDER BY total DESC LIMIT 5
''',
          variables: [Variable.withInt(startMonth.millisecondsSinceEpoch)],
        )
        .get();

    final last = await db.customSelect('''
SELECT t.type, t.amount, t.note, t.occurred_at, c.name AS category
FROM transactions t JOIN categories c ON c.id = t.category_id
WHERE t.deleted_at IS NULL
  AND t.source != 'adjustment'
ORDER BY t.occurred_at DESC LIMIT 20
''').get();

    return {
      'today_date': formatDateLength(DateTime.now()),
      'total_balance': totalComponentsBalance(components),
      'balance_per_wallet': {for (final s in balance) s.name: s.balance},
      'targets_included_in_total': computeTarget,
      'balance_per_target': {for (final p in progress) p.name: p.collected},
      'today': {'income': dayThis.inflow, 'expense': dayThis.outflow},
      'this_month': {
        'income': month.read<int>('inflow'),
        'expense': month.read<int>('outflow'),
      },
      'top_expense_categories': [
        for (final r in topCategory)
          {'category': r.read<String>('name'), 'total': r.read<int>('total')},
      ],
      'recent_transactions': [
        for (final r in last)
          {
            'type': r.read<String>('type'),
            'amount': r.read<int>('amount'),
            'category': r.read<String>('category'),
            'note': r.data['note'],
            'time': DateTime.fromMillisecondsSinceEpoch(
              r.read<int>('occurred_at'),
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
      AppLog.instance.info(AppLogArea.ai, 'question_sent');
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
      final source = answer.source;
      AppLog.instance.info(
        AppLogArea.ai,
        'answer_received',
        fields: {'provider': source?.provider.name ?? 'legacy'},
      );
      setState(() {
        _message.add(
          ChatMessage.assistant(
            answer.text,
            responder: source == null
                ? null
                : '${source.provider.name} · ${source.model}',
          ),
        );
        _busy = false;
      });
    } on AciskuFailure catch (e) {
      AppLog.instance.error(AppLogArea.ai, 'request_failed', error: e);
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
    final themeData = Theme.of(context);
    final key = ref.watch(availableKeyAiProvider);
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
      body: key.when(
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
                              color: themeData.colorScheme.surfaceContainerHigh,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.auto_awesome_outlined,
                              size: sizeSymbol * 0.41,
                              color: themeData.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: Spacing.lg),
                          Text(
                            'Asisten lagi nganggur',
                            textAlign: TextAlign.center,
                            style: themeData.textTheme.titleMedium,
                          ),
                          const SizedBox(height: Spacing.xs),
                          Text(
                            'Tambahkan sumber AI dulu (Google AI, Groq, atau '
                            'yang lain) biar gue bisa nyindir pengeluaran lo.',
                            textAlign: TextAlign.center,
                            style: themeData.textTheme.bodySmall,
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
                          style: themeData.textTheme.bodySmall,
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
    final themeData = Theme.of(context);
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
                    color: themeData.colorScheme.primary,
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    'Tanya apa aja soal duit lo',
                    textAlign: TextAlign.center,
                    style: themeData.textTheme.titleMedium,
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
    final themeData = Theme.of(context);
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
            ? themeData.colorScheme.errorContainer
            : fromSaya
            ? themeData.colorScheme.primary
            : themeData.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.card),
        border: fromSaya || message.failed
            ? null
            : Border.all(color: themeData.colorScheme.outline),
      ),
      child: Text(
        message.text,
        style: themeData.textTheme.bodyMedium?.copyWith(
          color: fromSaya
              ? themeData.colorScheme.onPrimary
              : message.failed
              ? themeData.colorScheme.onErrorContainer
              : themeData.colorScheme.onSurface,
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
                    color: themeData.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: Spacing.xs),
                  Text(
                    responder,
                    style: themeData.textTheme.bodySmall?.copyWith(
                      color: themeData.colorScheme.onSurfaceVariant,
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
