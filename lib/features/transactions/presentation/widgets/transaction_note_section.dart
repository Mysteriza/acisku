import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/format/icons.dart';
import '../../../../core/providers.dart';
import '../../../../core/stream_providers.dart';
import '../../../../core/theme/metrics.dart';
import '../../../../core/widgets/delete_confirmation.dart';
import '../../data/transaction_repository.dart';

/// Note input plus quick-fill suggestions and the manage-notes sheet.
class TransactionNoteSection extends StatelessWidget {
  const TransactionNoteSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.type,
    required this.categoryId,
    required this.listCategory,
    required this.onSelect,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String type;
  final String? categoryId;
  final List<Category> listCategory;
  final void Function(String note, String? categoryId) onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          focusNode: focusNode,
          maxLength: 200,
          decoration: const InputDecoration(
            labelText: 'Catatan (opsional)',
            hintText: 'Misal: makan siang',
          ),
          // Notes are independent of the filling chain: can be typed at any time,
          // including before a category is selected.
        ),
        _SaranNote(
          note: controller,
          type: type,
          categoryId: categoryId,
          listCategory: listCategory,
          onSelect: onSelect,
        ),
      ],
    );
  }
}

/// The one keyword to one record rule.
///
/// Used suggestion panel (for sorting) and "All notes" sheet (for
/// filter), so that a keyword does not have two different meanings in two
/// place. The ranking: matches at the beginning of the text, then at the beginning of the word, then in the middle
/// said.
class _MatcherNote {
  _MatcherNote(String typing)
    : key = typing.trim().toLowerCase(),
      _prefixWord = RegExp(
        '(^|\\s)${RegExp.escape(typing.trim().toLowerCase())}',
      );

  /// Keywords that have been tidied up; empty means no filter.
  final String key;

  final RegExp _prefixWord;

  bool get empty => key.isEmpty;

  /// `0` beginning of text, `1` beginning of word, `2` middle of word, `-1` do not match.
  ///
  /// Empty keywords are assumed to match everything so that the caller does not
  /// need to branch for that situation.
  int ranking(String note) {
    if (key.isEmpty) return 0;
    final text = note.toLowerCase();
    if (text.startsWith(key)) return 0;
    if (_prefixWord.hasMatch(text)) return 1;
    if (text.contains(key)) return 2;
    return -1;
  }
}

/// Quick fill of previously used notes.
///
/// The list is taken from transaction history **that type only**, so please note
/// Expenditures, Income and Transfers never mix. If category
/// once selected, the list narrows down to that category; if not, that's all.
class _SaranNote extends ConsumerStatefulWidget {
  const _SaranNote({
    required this.note,
    required this.type,
    required this.categoryId,
    required this.listCategory,
    required this.onSelect,
  });

  /// Note column being filled in; used to sort suggestions.
  final TextEditingController note;

  /// Currently open transaction type: `pengeluaran`, `pemasukan`, or
  /// `TransactionRepository.tipeTransfer`.
  final String type;
  final String? categoryId;
  final List<Category> listCategory;
  final void Function(String note, String? categoryId) onSelect;

  @override
  ConsumerState<_SaranNote> createState() => _SaranNoteState();
}

class _SaranNoteState extends ConsumerState<_SaranNote> {
  /// The number of chips that appear before all are requested.
  static const int _visibleStart = 10;

  Category? _category(String? id) {
    if (id == null) return null;
    for (final k in widget.listCategory) {
      if (k.id == id) return k;
    }
    return null;
  }

  /// Suggestions that match the contents of the column, most relevant first.
  ///
  /// When a column is empty, the list is returned as is (most recent). I see
  /// there are typings, **only** notes containing those typings are suggested:
  /// displays unrelated notes while the user types
  /// To make the correct suggestion, you have to look for it by shifting the series.
  ///
  /// The original (latest) order is used for matches with the same rank.
  List<NoteHistory> _filterOut(List<NoteHistory> list, _MatcherNote search) {
    if (search.empty) return list;

    final suitable = <({int ranking, int sortOrder, NoteHistory note})>[];
    for (var i = 0; i < list.length; i++) {
      final ranking = search.ranking(list[i].note);
      if (ranking < 0) continue;
      suitable.add((ranking: ranking, sortOrder: i, note: list[i]));
    }

    // The original order is used for notes of the same rank, so the suggestion is not
    // varies between beats.
    suitable.sort(
      (a, b) => a.ranking != b.ranking
          ? a.ranking.compareTo(b.ranking)
          : a.sortOrder.compareTo(b.sortOrder),
    );
    return [for (final c in suitable) c.note];
  }

  /// `true` if the column contents are exactly the same as one saved record.
  ///
  /// That situation occurs after the user taps on a suggestion. Recommend
  /// Newly used notes are useless, and filter by text
  /// which is already intact makes the pill row suddenly empty even though the user isn't
  /// looking for anything.
  bool _alreadyIntact(List<NoteHistory> list, _MatcherNote search) {
    if (search.empty) return false;
    return list.any((c) => c.note.toLowerCase() == search.key);
  }

  Future<void> _openAll(String typing) async {
    final option = await showModalBottomSheet<NoteHistory>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: _AllNote(
          type: widget.type,
          categoryId: widget.categoryId,
          labelCategory: (id) => _category(id)?.name,
          onManage: _manage,
          startSearch: typing.trim(),
        ),
      ),
    );
    if (option == null || !mounted) return;
    widget.onSelect(option.note, option.categoryId);
  }

  /// Change or delete a record.
  ///
  /// Notes are not separate entities: changing them means changing their text
  /// on all transactions that use it, and deleting it means
  /// clear the note. Because both touch history, amounts
  /// Affected transactions are mentioned first.
  Future<void> _manage(NoteHistory c) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah catatan'),
              subtitle: Text(c.note),
              onTap: () => Navigator.of(context).pop('ubah'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Hapus catatan'),
              subtitle: const Text(
                'Transaksinya tetap ada, catatannya dikosongkan.',
              ),
              onTap: () => Navigator.of(context).pop('hapus'),
            ),
            const SizedBox(height: Spacing.sm),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'ubah') {
      await _editNote(c);
    } else {
      await _deleteNote(c);
    }
  }

  Future<void> _editNote(NoteHistory c) async {
    final fresh = await showDialog<String>(
      context: context,
      builder: (_) => _DialogEditNote(start: c.note),
    );
    if (!mounted || fresh == null || fresh.isEmpty || fresh == c.note) return;

    final repo = await ref.read(transactionRepositoryProvider.future);
    final amount = await repo.replaceNote(
      previous: c.note,
      fresh: fresh,
      type: widget.type,
    );
    if (!mounted) return;

    // Columns that currently contain old text are also updated, so that they are saved
    // no different from what it looks like.
    if (widget.note.text.trim() == c.note) {
      widget.onSelect(fresh, c.categoryId);
    }
    if (amount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Catatan diubah pada $amount transaksi.')),
      );
    }
  }

  Future<void> _deleteNote(NoteHistory c) async {
    final repo = await ref.read(transactionRepositoryProvider.future);
    final amount = await repo.amountNote(c.note, type: widget.type);
    if (!mounted) return;

    // Use mutual confirmation so that the form of the dialogue is the same as
    // other deletions in this app.
    final yakin = await confirmSimple(
      context,
      title: 'Hapus catatan "${c.note}"?',
      message: amount == 0
          ? 'Catatan ini tidak dipakai transaksi mana pun.'
          : 'Dipakai $amount transaksi. Catatannya dikosongkan; nominal, '
                'dompet, kategori, dan tanggalnya tidak berubah.',
    );
    if (!yakin || !mounted) return;

    await repo.deleteNote(c.note, type: widget.type);
    if (!mounted) return;
    if (widget.note.text.trim() == c.note) {
      widget.note.text = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final saran =
        ref
            .watch(
              noteHistoryProvider((
                type: widget.type,
                categoryId: widget.categoryId,
              )),
            )
            .value ??
        const <NoteHistory>[];
    if (saran.isEmpty) return const SizedBox.shrink();

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.note,
      builder: (context, value, _) {
        final search = _MatcherNote(value.text);
        final filtering = !search.empty && !_alreadyIntact(saran, search);
        final suitable = filtering ? _filterOut(saran, search) : saran;
        // With no results, the series is not cleared: the user decides to choose
        // manual still requires the pill to be tapped. What is displayed is a note
        // latest, with one line of information to make it clear the pills are not results
        // search.
        final withoutResults = filtering && suitable.isEmpty;
        final sort = withoutResults ? saran : suitable;
        final visible = sort.take(_visibleStart).toList();

        return Padding(
          padding: const EdgeInsets.only(top: Spacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                filtering && !withoutResults
                    ? 'Saran catatan'
                    : 'Catatan terakhir',
                style: themeData.textTheme.labelSmall?.copyWith(
                  color: themeData.colorScheme.onSurfaceVariant,
                ),
              ),
              if (withoutResults) ...[
                const SizedBox(height: Spacing.xs),
                Text(
                  'Tidak ada catatan yang cocok. Berikut catatan terbaru.',
                  style: themeData.textTheme.bodySmall?.copyWith(
                    color: themeData.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: Spacing.xs),
              // One line shifted sideways. The height follows the content,
              // not a fixed number: with enlarged system letters, the pill is
              // higher will be cut if the row is pegged. Because
              // only ten pills appear, all can be built at once
              // without significant costs.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < visible.length; i++) ...[
                      if (i > 0) const SizedBox(width: Spacing.sm),
                      GestureDetector(
                        // Long press = manage notes. The regular beat remains
                        // fill in the fields, so there are no extra buttons.
                        onLongPress: () => _manage(visible[i]),
                        child: ActionChip(
                          avatar: _avatar(visible[i]),
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160),
                            child: Text(
                              visible[i].note,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          onPressed: () => widget.onSelect(
                            visible[i].note,
                            visible[i].categoryId,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _openAll(withoutResults ? '' : search.key),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                ),
                child: Text(
                  filtering && !withoutResults
                      ? 'Cari "${search.key}" di semua catatan (${saran.length})'
                      : 'Semua catatan (${saran.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The category icon that note belongs to.
  ///
  /// Always displayed, including when a category is selected: hides it
  /// makes the display change itself just because one pill is tapped, and the icon
  /// still useful as a context marker for each note. Pills without icons too
  /// makes the row look uneven, so there's always a replacement icon.
  Widget _avatar(NoteHistory c) {
    final category = _category(c.categoryId);

    // Uncategorized fund transfer records.
    if (c.categoryId == null) {
      return const CircleAvatar(
        backgroundColor: Color(0x1AFFFFFF),
        child: Icon(Icons.swap_horiz, size: 14),
      );
    }

    // The category has been deleted but the record is still saved as history.
    if (category == null) {
      return const CircleAvatar(
        backgroundColor: Color(0x1AFFFFFF),
        child: Icon(Icons.label_outline, size: 14),
      );
    }

    return CircleAvatar(
      backgroundColor: Color(category.color).withValues(alpha: 0.16),
      child: Icon(
        iconFrom(category.icon),
        size: 14,
        color: Color(category.color),
      ),
    );
  }
}

/// Change note dialog.
///
/// The controller belongs to the dialog, not the caller: if the caller does
/// throw it away, the field still rebuilds during the close and Flutter animations
/// throws "controller used after being disposed".
class _DialogEditNote extends StatefulWidget {
  const _DialogEditNote({required this.start});

  final String start;

  @override
  State<_DialogEditNote> createState() => _DialogEditNoteState();
}

class _DialogEditNoteState extends State<_DialogEditNote> {
  late final TextEditingController _text = TextEditingController(
    text: widget.start,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah catatan'),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: 200,
        decoration: const InputDecoration(labelText: 'Catatan'),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            minimumSize: const Size(64, Spacing.targetTouch),
            padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          ),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_text.text.trim()),
          style: dialogButtonStyle(context),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

/// Complete list of notes, searchable, scrollable and manageable.
///
/// Watch the provider yourself so that the results of changes/deletion are immediately visible without
/// close the sheet.
class _AllNote extends ConsumerStatefulWidget {
  const _AllNote({
    required this.type,
    required this.categoryId,
    required this.labelCategory,
    required this.onManage,
    this.startSearch = '',
  });

  final String type;
  final String? categoryId;
  final String? Function(String? categoryId) labelCategory;
  final Future<void> Function(NoteHistory note) onManage;

  /// Keywords that have been typed in the notes column, in order to open this sheet
  /// continuing the same search, not starting from zero.
  final String startSearch;

  @override
  ConsumerState<_AllNote> createState() => _AllNoteState();
}

class _AllNoteState extends ConsumerState<_AllNote> {
  late final TextEditingController _column = TextEditingController(
    text: widget.startSearch,
  );
  late String _search = widget.startSearch;

  @override
  void dispose() {
    _column.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final all =
        ref
            .watch(
              noteHistoryProvider((
                type: widget.type,
                categoryId: widget.categoryId,
              )),
            )
            .value ??
        const <NoteHistory>[];
    // Same matching rules as the suggestion panel, so one keyword
    // means the same in both places.
    final search = _MatcherNote(_search);
    final results = [
      for (final c in all)
        if (search.ranking(c.note) >= 0) c,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Semua catatan', style: themeData.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _column,
            autofocus: false,
            decoration: const InputDecoration(
              labelText: 'Cari catatan',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) => setState(() => _search = value),
          ),
          const SizedBox(height: Spacing.sm),
          Flexible(
            child: results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Spacing.lg),
                    child: Text(
                      'Tidak ada catatan yang cocok.',
                      textAlign: TextAlign.center,
                      style: themeData.textTheme.bodySmall,
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: results.length,
                    itemBuilder: (context, i) {
                      final c = results[i];
                      final name = widget.labelCategory(c.categoryId);
                      return ListTile(
                        dense: true,
                        // ListTile's default leaves another 16 dp out of the box
                        // touch 48 dp, so that the three dots appear indented
                        // middle and not aligned right with other columns. Side
                        // right closed; the touch box remains 48 dp and
                        // stays attached to the edge, so there are no touch targets
                        // which is shrinking.
                        contentPadding: const EdgeInsetsDirectional.only(
                          start: Spacing.lg,
                          end: Spacing.xs,
                        ),
                        title: Text(
                          c.note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: name == null ? null : Text(name),
                        trailing: IconButton(
                          tooltip: 'Ubah atau hapus catatan',
                          icon: const Icon(Icons.more_vert),
                          onPressed: () => widget.onManage(c),
                        ),
                        onTap: () => Navigator.of(context).pop(c),
                        onLongPress: () => widget.onManage(c),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
