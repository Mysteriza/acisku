import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/log_debug.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/permissions/permission_service.dart';
import '../../../services/voice/speech_service.dart';
import '../../../services/voice/voice_transaction_parser.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/data/goal_repository.dart';
import '../../wallets/presentation/wallet_sheet.dart';
import '../data/transaction_repository.dart';

/// The initial form form is used when a transaction comes from a bank notification.
///
/// The nominal amount, type and wallet are known; category intentionally **not**
/// predictable because only the user knows where the money goes.
class PrefixTransaction {
  const PrefixTransaction({
    required this.amount,
    required this.type,
    this.walletId,
    this.note,
    this.doubtful = false,
  });

  final int amount;
  final String type;
  final String? walletId;
  final String? note;

  /// The type of transaction is a result of guesswork, not from the marker words in the notification.
  final bool doubtful;
}

/// Three things can be noted from this screen: money going out, money coming in, and
/// transfer of funds between wallets.
enum ModeRecord { expense, income, transfer }

/// Form to add and change transactions.
class AddTransactionPage extends ConsumerStatefulWidget {
  const AddTransactionPage({
    super.key,
    this.transactionId,
    this.startWithSound = false,
    this.prefix,
    this.machineSound,
  });

  final String? transactionId;

  /// Opens the voice recording sheet as soon as the screen appears.
  final bool startWithSound;

  /// Initial entry for new transactions; ignored when modifying old transactions.
  final PrefixTransaction? prefix;

  /// Replacement sound machine, just for testing. `null` means microphone
  /// device via [SpeechService].
  final MachineSound? machineSound;

  @override
  ConsumerState<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends ConsumerState<AddTransactionPage>
    with WidgetsBindingObserver {
  final _note = TextEditingController();
  final _amount = TextEditingController();

  /// Note + suggestion block; scrolling reference when the notes column is focused.
  final _keyNote = GlobalKey();

  /// The note column is below the entry chain. Once he was focused, the keyboard
  /// appears and covers the bottom of the screen; without scrolling, new column
  /// when tapped, it doesn't show up.
  final _focusNote = FocusNode();

  ModeRecord _mode = ModeRecord.expense;
  int _value = 0;
  String? _walletId;

  /// Source of savings funds, used if expenses are paid from target funds.
  /// Nullifies each other with [_walletId].
  String? _goalId;
  String? _categoryId;

  /// Origin and destination wallets for transfer mode.
  String? _fromId;
  String? _toId;

  DateTime _time = DateTime.now();
  String _source = TransactionSource.manual;
  bool _busy = false;

  /// The ballot sheet is open; prevent two sheets fighting over the microphone.
  bool _soundOpen = false;

  /// The type of transaction is still a guess from the bank notification. Disappears as soon as the user
  /// choose your own type.
  bool _doubtful = false;

  /// Transaction type for expenditure/input mode.
  String get _type => _mode == ModeRecord.income
      ? TransactionType.income
      : TransactionType.expense;

  /// Filling chain: amount → source of funds → category → note.
  bool get _amountFilled => _value > 0;
  bool get _sourceChosen => _walletId != null || _goalId != null;
  bool get _categoryChosen => _categoryId != null;

  /// Transfers only require an amount and two different wallets.
  bool get _valid => _mode == ModeRecord.transfer
      ? _amountFilled &&
            _fromId != null &&
            _toId != null &&
            _fromId != _toId &&
            !_busy
      : _amountFilled && _sourceChosen && _categoryChosen && !_busy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focusNote.addListener(_momentFocusNote);
    if (widget.transactionId != null) _load();
    _usePrefix();
    if (widget.startWithSound) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openSound();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusNote.removeListener(_momentFocusNote);
    _focusNote.dispose();
    _note.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _momentFocusNote() {
    if (!_focusNote.hasFocus) return;
    _scrollToNote();
  }

  @override
  void didChangeMetrics() {
    // The keyboard changes the viewport height. As long as the note column is filled in, follow it up
    // again so that the note block stays above the keyboard — first rolling
    // occurs before the keyboard finishes appearing and its height changes.
    if (_focusNote.hasFocus) _scrollToNote();
  }

  /// Scroll as necessary until the note block appears intact.
  ///
  /// It used to be that the page scrolled to the bottom (`maxScrollExtent`). It's always been that way
  /// beyond the border: the rest of the bottom padding also appears as empty space in the
  /// on the keyboard. `keepVisibleAtEnd` only shifts if the block is correct
  /// truncated, and stops once its bottom edge touches the edge of the viewport.
  ///
  /// Executed after the next frame: when the focus moves, the viewport height
  /// not taking into account the keyboard.
  void _scrollToNote() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final blok = _keyNote.currentContext;
      if (blok == null) return;
      Scrollable.ensureVisible(
        blok,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Fill out the form from the bank notification: nominal, type, wallet, and
  /// The initial notes are also filled in, so the rest is just categories.
  void _usePrefix() {
    final prefix = widget.prefix;
    if (prefix == null || widget.transactionId != null) return;

    _mode = prefix.type == TransactionType.income
        ? ModeRecord.income
        : ModeRecord.expense;
    _value = prefix.amount;
    _amount.text = formatRupiah(prefix.amount, withSymbol: false);
    _walletId = prefix.walletId;
    _note.text = prefix.note ?? '';
    _doubtful = prefix.doubtful;
    _source = TransactionSource.manual;
  }

  /// Fill in the form with old data so that saving does not overwrite it
  /// empty value.
  Future<void> _load() async {
    final repo = await ref.read(transactionRepositoryProvider.future);
    final t = await repo.searchOne(widget.transactionId!);
    if (t == null || !mounted) return;
    setState(() {
      _mode = t.type == TransactionType.income
          ? ModeRecord.income
          : ModeRecord.expense;
      _value = t.amount;
      _amount.text = formatRupiah(t.amount, withSymbol: false);
      _walletId = t.walletId;
      _goalId = t.goalId;
      _categoryId = t.categoryId;
      _note.text = t.note ?? '';
      _time = DateTime.fromMillisecondsSinceEpoch(t.occurredAt);
      _source = t.source;
    });
  }

  Future<void> _delete() async {
    final yakin = await confirmSimple(
      context,
      title: 'Hapus transaksi?',
      message: 'Transaksi ini akan hilang dari riwayat dan laporan.',
    );
    if (!yakin || !mounted) return;

    final repo = await ref.read(transactionRepositoryProvider.future);
    await repo.delete(widget.transactionId!);
    if (mounted) Navigator.of(context).pop();
  }

  /// Notifies that one option cannot be used yet.
  ///
  /// A short vibration makes the user aware the pressure is registered, then order
  /// explain what is missing. Disabled options will be silent
  /// feels like the app is broken.
  void _remind(String message) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> _selectTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _time,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('id', 'ID'),
    );
    if (date == null || !mounted) return;

    final hour = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_time),
    );
    setState(() {
      _time = DateTime(
        date.year,
        date.month,
        date.day,
        hour?.hour ?? _time.hour,
        hour?.minute ?? _time.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_valid) return;
    setState(() => _busy = true);

    try {
      final repo = await ref.read(transactionRepositoryProvider.future);
      final note = _note.text.trim().isEmpty ? null : _note.text.trim();
      final moveWallet = _mode == ModeRecord.transfer;

      if (moveWallet) {
        await repo.saveTransfer(
          fromWalletId: _fromId!,
          toWalletId: _toId!,
          amount: _value,
          note: note,
          occurredAt: _time,
        );
        LogDebug.instance.info('Transfer antar dompet disimpan.');
      } else {
        await repo.save(
          id: widget.transactionId,
          type: _type,
          amount: _value,
          walletId: _walletId,
          goalId: _goalId,
          categoryId: _categoryId!,
          note: note,
          occurredAt: _time,
          source: _source,
        );
        // The nominal is deliberately not recorded: debug.log is a normal file, while the contents
        // finances are encrypted in the database.
        LogDebug.instance.info(
          'Transaksi ${widget.transactionId == null ? 'baru' : 'diubah'}: '
          '$_type.',
        );
      }
      await syncWidget(ref);

      if (!mounted) return;
      final message = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      if (moveWallet) {
        message.showSnackBar(
          const SnackBar(content: Text('Transfer tersimpan.')),
        );
      }
    } on AciskuFailure catch (e) {
      // The message from the data layer is in Indonesian and states the reason
      // (eg. remaining savings funds), so there is no need to change the general message.
      // The log only records the type: the message contains the amount of money, whereas
      // regular file debug.log (see LogDebug.error).
      LogDebug.instance.error('Transaksi gagal disimpan: ${e.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        setState(() => _busy = false);
      }
    } on Object catch (e, trace) {
      LogDebug.instance.error('Transaksi gagal disimpan', e, trace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi gagal disimpan. Coba lagi.')),
        );
        setState(() => _busy = false);
      }
    }
  }

  /// Create a new category from within the form then select it when chained
  /// the filling is ready. Without nominal and source, the categories are still created and
  /// appears in the list — the user just has to select it after the other fields are complete.
  Future<void> _addCategory() async {
    final id = await addCategory(context, type: _type);
    if (!mounted || id == null) return;
    if (_amountFilled && _sourceChosen) {
      setState(() => _categoryId = id);
    }
  }

  /// Create a wallet from within this form.
  ///
  /// The wallet form opens as a sheet on top of the form, not a page
  /// new: transaction fields that have been typed are not lost. New wallet
  /// is made immediately selected, so users don't need to look for it again.
  Future<void> _createWallet() async {
    final fresh = await showFormWallet(context);
    if (!mounted || fresh == null) return;

    setState(() {
      if (_mode == ModeRecord.transfer) {
        if (_fromId == null) {
          _fromId = fresh;
        } else if (_toId == null && _fromId != fresh) {
          _toId = fresh;
        }
      } else {
        _walletId = fresh;
      }
    });
  }

  Future<void> _openSound() async {
    // Two sheets at once will fight over the microphone, so the tap repeats
    // ignored as long as the first sheet is still open.
    if (_soundOpen) return;
    _soundOpen = true;

    final results = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SheetSound(service: widget.machineSound),
    );
    _soundOpen = false;
    if (results == null || results.isEmpty || !mounted) return;

    // Read from the provider that has been displayed on this page. Providers who
    // unwatched is null here, and the empty list is what it was
    // making categories never fill (§4.31b).
    final listWallet = ref.read(walletActiveProvider).value ?? const [];
    final listCategory = ref.read(categoryAllProvider).value ?? const [];
    // Note history is separated by type: remarks in the Expenses tab are not permitted
    // use Entry or Transfer notes, so you can learn the categories
    // remains accurate (§4.31f).
    final historyNote =
        ref
            .read(
              noteHistoryProvider((
                type: _mode == ModeRecord.transfer
                    ? TransactionRepository.typeTransfer
                    : _type,
                categoryId: null,
              )),
            )
            .value ??
        const <NoteHistory>[];
    final oldNote = [for (final c in historyNote) c.note];

    // Recognition is completely local: no AI calls, so the form is filled
    // as soon as the recording is finished. Fixed unrecognized speech
    // produces a blank instead of waiting for the network.
    final parse = parseSpeech(
      transcript: results,
      typeStart: _type,
      wallet: listWallet,
      category: listCategory,
      noteSaved: oldNote,
      // Notes that have been recorded teach their own category: utterances that
      // does not contain any keywords but remains populated if the record is known.
      // The funds transfer record has no category, so it is skipped.
      categoryNote: {
        for (final c in historyNote)
          if (c.categoryId != null) c.note.toLowerCase(): c.categoryId!,
      },
    );

    if (parse.transfer && widget.transactionId != null) {
      _remind('Transaksi lama tidak bisa diubah menjadi transfer.');
      return;
    }

    setState(() {
      _source = TransactionSource.sound;
      _doubtful = false;

      // The latest greeting replaces previous entries, including columns that are not
      // called again — so that two records do not mix up two transactions.
      if (parse.transfer) {
        _mode = ModeRecord.transfer;
        _fromId = parse.walletFromId;
        _toId = parse.walletToId;
      } else {
        _mode = parse.type == TransactionType.income
            ? ModeRecord.income
            : ModeRecord.expense;
        _walletId = parse.walletId;
        // Speech only recognizes the name of the wallet; selecting it returns the source
        // from savings to wallet so that you don't have two sources at once.
        _goalId = null;
        _categoryId = parse.categoryId;
      }

      _value = parse.amount ?? 0;
      _amount.text = parse.amount == null
          ? ''
          : formatRupiah(parse.amount!, withSymbol: false);
      _note.text = parse.note ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    // One category list for the entire page, filtered by type below.
    final category = ref.watch(categoryAllProvider);
    final wallet = ref.watch(walletActiveProvider);
    // Savings are only offered as a source of expenses; in Input mode
    // and Transfer list is not used.
    final savings = _mode == ModeRecord.expense
        ? (ref.watch(targetProvider).value ?? const <SavingsGoal>[])
        : const <SavingsGoal>[];
    final remainingSavings = {
      for (final p
          in ref.watch(progressTargetProvider).value ?? const <GoalProgress>[])
        p.goalId: p.collected,
    };
    // The balance of each wallet uses a list of funding sources for users to see
    // fill your wallet before choosing it. One query is the same as Home.
    final balanceWallet = {
      for (final s
          in ref.watch(balanceWalletProvider).value ?? const <WalletBalance>[])
        s.walletId: s.balance,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.transactionId == null ? 'Tambah Transaksi' : 'Ubah Transaksi',
        ),
        actions: [
          IconButton(
            onPressed: _openSound,
            icon: const Icon(Icons.mic_none),
            tooltip: 'Input suara',
          ),
          if (widget.transactionId != null)
            IconButton(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus transaksi',
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.sm,
            Spacing.lg,
            Spacing.md,
          ),
          child: FilledButton(
            onPressed: _valid ? _save : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Spacing.targetTouch),
            ),
            child: Text(
              _busy
                  ? 'Menyimpan…'
                  : _mode == ModeRecord.transfer
                  ? 'Simpan Transfer'
                  : 'Simpan Transaksi',
            ),
          ),
        ),
      ),
      body: ListView(
        // Without `+ 96`: this page has no FAB, so 96 dp remain below
        // just being a blank space that appears full as the page is scrolled
        // to the tip — looks like an empty tail above the keyboard.
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          Spacing.lg,
          Spacing.lg,
          Spacing.xl,
        ),
        children: [
          SegmentedButton<ModeRecord>(
            // Three long labels won't fit if each segment also contains an icon
            // and select mark: on a 360 dp screen the label folds in three
            // the line is then truncated by the height of the segment. So just text, one line,
            // no select icon; the selected state remains visible from the background.
            segments: [
              const ButtonSegment(
                value: ModeRecord.expense,
                label: Text(
                  'Pengeluaran',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const ButtonSegment(
                value: ModeRecord.income,
                label: Text(
                  'Pemasukan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Old transactions cannot be converted into transfers: the line
              // lives in the transaction table, while transfers have a table
              // yourself.
              if (widget.transactionId == null)
                const ButtonSegment(
                  value: ModeRecord.transfer,
                  label: Text(
                    'Transfer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            ),
            selected: {_mode},
            onSelectionChanged: (option) {
              setState(() {
                _mode = option.first;
                _categoryId = null;
                // Users have determined the type themselves.
                _doubtful = false;
              });
            },
          ),
          if (_doubtful) ...[
            const SizedBox(height: Spacing.sm),
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: themeData.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: Spacing.sm),
                Expanded(
                  child: Text(
                    'Jenis transaksi ditebak dari notifikasi. Periksa sebelum '
                    'menyimpan.',
                    style: themeData.textTheme.bodySmall?.copyWith(
                      color: themeData.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: Spacing.lg),
          SoftCard(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.lg,
              vertical: Spacing.md,
            ),
            child: Column(
              children: [
                Text(
                  'JUMLAH',
                  style: themeData.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.1,
                    color: themeData.colorScheme.onSurfaceVariant,
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _amount,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          const RupiahInputFormatter(),
                        ],
                        style: themeData.textTheme.displaySmall,
                        // This card has become a stuffing box. Giving theme
                        // enabledBorder and filled, so both should be
                        // explicit shutdown; `border` is not enough.
                        decoration: const InputDecoration(
                          hintText: '0',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (text) {
                          final value = parseRupiah(text) ?? 0;
                          // Wallet and category options are intentionally NOT included
                          // cleared when nominal changes — including when
                          // the user deletes the numbers to retype them.
                          // Clearing it makes the option disappear silently
                          // and the Save button dies without explanation.
                          setState(() => _value = value);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.xl),
          if (_mode == ModeRecord.transfer)
            _WalletTransfer(
              wallet: wallet,
              balanceWallet: balanceWallet,
              from: _fromId,
              to: _toId,
              onFrom: (id) => setState(() {
                _fromId = id;
                if (_toId == id) _toId = null;
              }),
              onTo: (id) => setState(() => _toId = id),
              onCreateWallet: _createWallet,
            )
          else ...[
            _SourceFund(
              wallet: wallet,
              balanceWallet: balanceWallet,
              savings: savings,
              remainingSavings: remainingSavings,
              walletId: _walletId,
              goalId: _goalId,
              onCreateWallet: _createWallet,
              // Only one source: choosing a wallet to release savings. Category
              // is source-independent, so no need to remove it.
              //
              // Can always be pressed: if the nominal value has not been filled in, the user is given
              // know via vibration and short messages, not a silence button.
              onSelectWallet: (d) {
                if (!_amountFilled) {
                  _remind('Isi nominal dulu sebelum memilih sumber dana.');
                  return;
                }
                setState(() {
                  _walletId = d.id;
                  _goalId = null;
                });
              },
              // Savings only appear as a source of expenditure: increasing funds
              // target is deposit, and the path is already on the target page.
              onSelectSavings: (t) {
                if (!_amountFilled) {
                  _remind('Isi nominal dulu sebelum memilih sumber dana.');
                  return;
                }
                setState(() {
                  _goalId = t.id;
                  _walletId = null;
                });
              },
            ),
            // The remaining savings funds are listed below the list, not in the row:
            // the number is the funds actually available, while the row
            // displays the amount that has been collected.
            //
            // Deleted targets do not appear in the list, so they remain
            // the funds are unknown. In that state the user is prompted
            // choose another source, instead of being shown the misleading number zero.
            if (_goalId != null)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: Text(
                  savings.any((t) => t.id == _goalId)
                      ? 'Dana tabungan tersisa '
                            '${formatRupiah(remainingSavings[_goalId] ?? 0)}.'
                      : 'Tabungan sumber sudah dihapus. Pilih sumber dana lain.',
                  style: themeData.textTheme.bodySmall?.copyWith(
                    color: savings.any((t) => t.id == _goalId)
                        ? themeData.colorScheme.onSurfaceVariant
                        : themeData.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: Spacing.xl),
            Text('Kategori', style: themeData.textTheme.labelMedium),
            const SizedBox(height: Spacing.sm),
            category.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('Kategori tidak dapat dimuat.'),
              data: (all) => GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: Spacing.sm,
                crossAxisSpacing: Spacing.sm,
                childAspectRatio: 3.4,
                children: [
                  for (final k in all)
                    if (k.type == _type)
                      _PlotCategory(
                        category: k,
                        active: _categoryId == k.id,
                        onTap: () {
                          if (!_amountFilled) {
                            _remind(
                              'Isi nominal dulu sebelum memilih kategori.',
                            );
                            return;
                          }
                          if (!_sourceChosen) {
                            _remind('Pilih sumber dana dulu, lalu kategori.');
                            return;
                          }
                          setState(() => _categoryId = k.id);
                        },
                      ),
                  _PlotNewCategory(onTap: _addCategory),
                ],
              ),
            ),
          ],
          const SizedBox(height: Spacing.xl),
          // The note + suggestion block is scrolled as one unit: scrolling
          // stops when the bottom edge of this block touches the edge of the viewport, so
          // suggestions remain visible without leaving empty space beneath them.
          Column(
            key: _keyNote,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _note,
                focusNode: _focusNote,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Misal: makan siang',
                ),
                // Notes do not follow the filling chain: can be typed at any time,
                // including when voice input fills it before a category is selected.
              ),
              _SaranNote(
                note: _note,
                type: _mode == ModeRecord.transfer
                    ? TransactionRepository.typeTransfer
                    : _type,
                categoryId: _mode == ModeRecord.transfer ? null : _categoryId,
                listCategory: category.value ?? const [],
                onSelect: (text, categoryId) => setState(() {
                  _note.text = text;
                  // Categories are only filled in if they don't already exist: when the category already exists
                  // selected, the list is already filtered, so there's no need
                  // changed.
                  if (_categoryId == null && categoryId != null) {
                    _categoryId = categoryId;
                  }
                }),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          OutlinedButton.icon(
            onPressed: _selectTime,
            icon: const Icon(Icons.event_outlined),
            label: Text('${formatDateLength(_time)} · ${formatHour(_time)}'),
          ),
          const SizedBox(height: Spacing.xl),
        ],
      ),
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
      builder: (_) => _AllNote(
        type: widget.type,
        categoryId: widget.categoryId,
        labelCategory: (id) => _category(id)?.name,
        onManage: _manage,
        startSearch: typing.trim(),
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
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_text.text.trim()),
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

/// Invitation to make a wallet when the wallet doesn't exist yet.
///
/// Without a wallet, transactions can't be stored — so it's a blank state here
/// must provide a way out, not just information. The old guide said
/// "make a wallet first on Home", even though Home doesn't have wallet creation;
/// this button directly opens the actual wallet form.
class _NotYetAvailableWallet extends StatelessWidget {
  const _NotYetAvailableWallet({required this.onCreate, this.message});

  final VoidCallback onCreate;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: themeData.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: themeData.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  message ??
                      'Belum ada dompet. Dompet dipakai untuk mencatat ke mana '
                          'uang masuk dan keluar.',
                  style: themeData.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: const Text('Buat dompet'),
          ),
        ],
      ),
    );
  }
}

/// Two wallet rows for transfers: origin and destination.
///
/// The wallet that has been selected as the origin no longer appears at the destination, so
/// it is not possible to transfer funds to the same wallet.
/// List of sources of funds: wallet, and on expenses, savings target.
///
/// The form is a row of labels, not a row of chips. Long names don't cut it
/// line, the balance of each source is visible, and wallets are no longer mixed with targets
/// savings without explanation.
///
/// The group can be folded. The wallet is open for almost all transactions
/// get paid from there; savings targets folded because they were only used occasionally
/// as a source of expenditure. That way the list doesn't force scrolling
/// long before getting to the categories.
class _SourceFund extends StatefulWidget {
  const _SourceFund({
    required this.wallet,
    required this.balanceWallet,
    required this.savings,
    required this.remainingSavings,
    required this.walletId,
    required this.goalId,
    required this.onCreateWallet,
    required this.onSelectWallet,
    required this.onSelectSavings,
  });

  final AsyncValue<List<Wallet>> wallet;
  final Map<String, int> balanceWallet;
  final List<SavingsGoal> savings;
  final Map<String, int> remainingSavings;
  final String? walletId;
  final String? goalId;
  final VoidCallback onCreateWallet;
  final ValueChanged<Wallet> onSelectWallet;
  final ValueChanged<SavingsGoal> onSelectSavings;

  @override
  State<_SourceFund> createState() => _SourceFundState();
}

class _SourceFundState extends State<_SourceFund> {
  bool _walletOpen = true;
  late bool _savingsOpen = widget.goalId != null;

  @override
  void didUpdateWidget(covariant _SourceFund previous) {
    super.didUpdateWidget(previous);
    // The source of savings can be selected from voting or old transactions;
    // the group must be open so that its choices are visible.
    if (widget.goalId != null && widget.goalId != previous.goalId) {
      _savingsOpen = true;
    }
  }

  // When open there are enough of them: the name of the option is already on the line, and
  // repeating it at the head of the group makes the name appear twice. Moment
  // folded, the name of the choice is the only clue remaining.
  String _summaryWallet(List<Wallet> list, bool open) {
    final amount = list.length == 1 ? '1 dompet' : '${list.length} dompet';
    if (open) return amount;
    for (final d in list) {
      if (d.id == widget.walletId) return d.name;
    }
    return amount;
  }

  String _summarySavings(bool open) {
    final amount = widget.savings.length == 1
        ? '1 target'
        : '${widget.savings.length} target';
    if (open) return amount;
    for (final t in widget.savings) {
      if (t.id == widget.goalId) {
        return t.name.isNotEmpty ? t.name : 'Tabungan';
      }
    }
    return amount;
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sumber dana', style: themeData.textTheme.labelMedium),
        const SizedBox(height: Spacing.sm),
        widget.wallet.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const Text('Sumber dana tidak dapat dimuat.'),
          data: (list) {
            if (list.isEmpty) {
              return _NotYetAvailableWallet(onCreate: widget.onCreateWallet);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _GroupSource(
                  title: 'Dompet',
                  summary: _summaryWallet(list, _walletOpen),
                  open: _walletOpen,
                  onToggle: () => setState(() => _walletOpen = !_walletOpen),
                  card: _CardOption(
                    row: [
                      for (final d in list)
                        _RowSource(
                          name: d.name,
                          icon: iconFrom(d.icon),
                          color: Color(d.color),
                          description: widget.balanceWallet[d.id] == null
                              ? null
                              : formatRupiah(widget.balanceWallet[d.id]!),
                          active: widget.walletId == d.id,
                          onTap: () => widget.onSelectWallet(d),
                        ),
                    ],
                  ),
                ),
                if (widget.savings.isNotEmpty) ...[
                  const SizedBox(height: Spacing.sm),
                  _GroupSource(
                    title: 'Target tabungan',
                    summary: _summarySavings(_savingsOpen),
                    open: _savingsOpen,
                    onToggle: () =>
                        setState(() => _savingsOpen = !_savingsOpen),
                    card: _CardOption(
                      row: [
                        for (final t in widget.savings)
                          _RowSource(
                            name: t.name.isNotEmpty ? t.name : 'Tabungan',
                            icon: iconFrom(t.icon),
                            color: Color(t.color),
                            description: formatRupiah(
                              widget.remainingSavings[t.id] ?? 0,
                            ),
                            active: widget.goalId == t.id,
                            onTap: () => widget.onSelectSavings(t),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One group of collapsible options, with a summary at the head.
class _GroupSource extends StatelessWidget {
  const _GroupSource({
    required this.title,
    required this.summary,
    required this.open,
    required this.onToggle,
    required this.card,
  });

  final String title;

  /// Short content when folded: name of active option, or number of sources.
  final String summary;
  final bool open;
  final VoidCallback onToggle;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(Radii.control),
            child: Container(
              constraints: const BoxConstraints(minHeight: Spacing.targetTouch),
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              child: Row(
                children: [
                  Text(title, style: themeData.textTheme.labelMedium),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: themeData.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: Spacing.xs),
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: themeData.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.xs),
            child: card,
          ),
      ],
    );
  }
}

/// The card contains rows of options separated by thin lines.
class _CardOption extends StatelessWidget {
  const _CardOption({required this.row});

  final List<Widget> row;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: themeData.colorScheme.outline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < row.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            row[i],
          ],
        ],
      ),
    );
  }
}

/// One row of options: colored icon, name, number description, select mark.
///
/// Select markers use the same language as the category tiles (background
/// `primaryContainer` and check `primary`), so one screen doesn't have two
/// meaning "chosen".
class _RowSource extends StatelessWidget {
  const _RowSource({
    required this.name,
    required this.icon,
    required this.color,
    required this.active,
    required this.onTap,
    this.description,
  });

  final String name;
  final IconData icon;
  final Color color;
  final String? description;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active
            ? themeData.colorScheme.primaryContainer
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: Spacing.targetTouch + 8,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.md,
              vertical: Spacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 16, color: color),
                ),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: themeData.textTheme.bodyMedium,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(width: Spacing.sm),
                  Text(
                    description!,
                    maxLines: 1,
                    style: themeData.textTheme.labelMedium,
                  ),
                ],
                const SizedBox(width: Spacing.sm),
                // Fixed width so that numbers in all rows are aligned to the right.
                SizedBox(
                  width: 18,
                  height: 18,
                  child: active
                      ? Icon(
                          Icons.check,
                          size: 18,
                          color: themeData.colorScheme.primary,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WalletTransfer extends StatelessWidget {
  const _WalletTransfer({
    required this.wallet,
    required this.balanceWallet,
    required this.from,
    required this.to,
    required this.onFrom,
    required this.onTo,
    required this.onCreateWallet,
  });

  final AsyncValue<List<Wallet>> wallet;
  final Map<String, int> balanceWallet;
  final String? from;
  final String? to;
  final ValueChanged<String> onFrom;
  final ValueChanged<String> onTo;
  final VoidCallback onCreateWallet;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Dari dompet', style: themeData.textTheme.labelMedium),
        const SizedBox(height: Spacing.sm),
        _series(chosen: from, onSelect: onFrom),
        const SizedBox(height: Spacing.xl),
        Text('Ke dompet', style: themeData.textTheme.labelMedium),
        const SizedBox(height: Spacing.sm),
        _series(chosen: to, onSelect: onTo, except: from),
      ],
    );
  }

  Widget _series({
    required String? chosen,
    required ValueChanged<String> onSelect,
    String? except,
  }) {
    return wallet.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const Text('Dompet tidak dapat dimuat.'),
      data: (list) {
        if (list.length < 2) {
          return _NotYetAvailableWallet(
            onCreate: onCreateWallet,
            message: list.isEmpty
                ? 'Belum ada dompet. Transfer butuh dua dompet.'
                : 'Transfer butuh dua dompet. Buat satu dompet lagi untuk '
                      'melanjutkan.',
          );
        }
        return _CardOption(
          row: [
            for (final d in list)
              if (d.id != except)
                _RowSource(
                  name: d.name,
                  icon: iconFrom(d.icon),
                  color: Color(d.color),
                  description: balanceWallet[d.id] == null
                      ? null
                      : formatRupiah(balanceWallet[d.id]!),
                  active: chosen == d.id,
                  onTap: () => onSelect(d.id),
                ),
          ],
        );
      },
    );
  }
}

/// Two-column category grid with icon badges and select marks.
class _PlotCategory extends StatelessWidget {
  const _PlotCategory({
    required this.category,
    required this.active,
    required this.onTap,
  });

  final Category category;
  final bool active;

  /// `null` means the plot cannot be used yet; the plot appears dim.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = Color(category.color);

    return Opacity(
      // Plots that have not been used appear dim, not just silent.
      opacity: onTap == null ? 0.45 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.control),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
          decoration: BoxDecoration(
            color: active
                ? themeData.colorScheme.primaryContainer
                : themeData.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(
              color: active
                  ? themeData.colorScheme.primary
                  : themeData.colorScheme.outline,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(iconFrom(category.icon), size: 15, color: color),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: themeData.textTheme.bodySmall,
                ),
              ),
              if (active)
                Icon(
                  Icons.check,
                  size: 16,
                  color: themeData.colorScheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "New category" tile at the end of the category list.
class _PlotNewCategory extends StatelessWidget {
  const _PlotNewCategory({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: themeData.colorScheme.outline),
        ),
        child: Row(
          children: [
            Icon(
              Icons.add,
              size: 18,
              color: themeData.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                'Kategori baru',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: themeData.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Voice recording sheet.
///
/// There's only one control: the microphone button. The recording stops itself after
/// the user is silent, then the sheet is immediately closed and the form is filled in — user
/// no need to press "Done" to save the speech. The only one
/// another button is **Cancel**.
class _SheetSound extends StatefulWidget {
  const _SheetSound({this.service});

  /// Replacement sound machine, just for testing.
  final MachineSound? service;

  @override
  State<_SheetSound> createState() => _SheetSoundState();
}

class _SheetSoundState extends State<_SheetSound> {
  // One machine for all applications: `initialize()` just once and status
  // from the plugin does not change owner when the sheet is reopened.
  late final MachineSound _service = widget.service ?? SpeechService.together;

  /// Display security: the sound machine may not have time to report completion,
  /// but the button should not continue to be visible recording. The value is the same as
  /// [SpeechService.LimitListen] so that this guard just becomes a net
  /// safety, instead of stopping the recording early.
  static const Duration _limitRecord = SpeechService.limitListen;

  String _text = '';
  String? _error;
  bool _record = false;
  bool _ready = false;
  Timer? _guard;

  /// Prevents sheet from being closed twice: `berhenti()` also triggers completed status.
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _guard?.cancel();
    // Sessions that are still running must be released; without this the next session
    // rejected identifier without news so the sheet feels unresponsive.
    unawaited(_service.cancel());
    super.dispose();
  }

  Future<void> _prepare({bool straightawayRecord = true}) async {
    final ok = await _service.prepare(
      momentDone: _momentRecordingDone,
      momentError: _momentError,
    );
    if (!mounted) return;

    setState(() {
      _ready = ok;
      // One text source: do not write a second sentence for the same failure.
      if (!ok) _error = SpeechService.messageNotReady;
    });

    // The microphone immediately turns on: the user presses the mic button to speak,
    // not for reading guides.
    if (ok && straightawayRecord) await _start();
  }

  /// Pressing the button while recording stops the recording early; otherwise
  /// is recording, a new recording starts.
  Future<void> _tapMicro() async {
    if (_record) {
      await _service.stop();
      return;
    }
    await _start();
  }

  Future<void> _start() async {
    // Buttons should not stay still. If the sound machine is not ready, prepare it again
    // once; If it still fails, the reason appears on the sheet.
    if (!_ready) {
      await _prepare(straightawayRecord: false);
      if (!_ready) return;
    }

    setState(() {
      _record = true;
      _error = null;
      _text = '';
    });

    _guard?.cancel();
    _guard = Timer(_limitRecord, () {
      if (!mounted || !_record) return;
      unawaited(_service.stop());
      _momentRecordingDone();
    });

    await _service.start((text) {
      if (mounted) setState(() => _text = text);
    });
  }

  /// The recording stops — either because of a pause, because of a timeout, or because
  /// button is pressed again. The button always returns to the idle state.
  void _momentRecordingDone() {
    _guard?.cancel();
    if (!mounted) return;
    setState(() => _record = false);
    _apply();
  }

  void _momentError(String message) {
    _guard?.cancel();
    if (!mounted) return;
    setState(() {
      _record = false;
      _error = message;
    });
  }

  /// Closing the sheet with final remarks; blank text rejected with message,
  /// not silent.
  void _apply() {
    if (_closed) return;
    final text = _text.trim();
    if (text.isEmpty) {
      if (_error == null) {
        setState(
          () => _error =
              'Ucapan tidak terdengar. Ketuk mikrofon untuk mengulang.',
        );
      }
      return;
    }
    _closed = true;
    Navigator.of(context).pop(text);
  }

  Future<void> _cancel() async {
    _closed = true;
    _guard?.cancel();
    await _service.cancel();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  /// Takes the user to the HP's Voice input screen.
  ///
  /// The voice recognition language can only be changed there; the application cannot
  /// forcing a language that is not yet installed on the device.
  Future<void> _openSettingsSound() async {
    final open = await PermissionService().openSettingsSound();
    if (!mounted || open) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengaturan suara tidak bisa dibuka dari sini.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.lg,
        Spacing.lg,
        MediaQuery.of(context).viewInsets.bottom + Spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _record ? 'Mendengarkan…' : 'Input suara',
              textAlign: TextAlign.center,
              style: themeData.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              _record
                  ? 'Sebutkan transaksinya. Berhenti sendiri saat kamu diam.'
                  : 'Ketuk mikrofon lalu sebutkan transaksinya.',
              textAlign: TextAlign.center,
              style: themeData.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.sm),
            // Language requested to the voice engine. Displayed because when HP
            // setting another language, Indonesian speech is recognized as a language
            // that — and it can't be changed from within the app.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.translate,
                  size: 16,
                  color: themeData.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: Spacing.xs),
                Flexible(
                  child: Text(
                    'Bahasa: ${SpeechService.labelLanguage} '
                    '(${SpeechService.language})',
                    style: themeData.textTheme.bodySmall?.copyWith(
                      color: themeData.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: Spacing.xs),
                TextButton(
                  onPressed: _openSettingsSound,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                  ),
                  child: const Text('Ubah'),
                ),
              ],
            ),
            const SizedBox(height: Spacing.sm),
            Container(
              constraints: const BoxConstraints(minHeight: 84),
              padding: const EdgeInsets.all(Spacing.md),
              decoration: BoxDecoration(
                color: themeData.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: themeData.colorScheme.outline),
              ),
              child: Text(
                _text.isEmpty ? 'Belum ada ucapan.' : _text,
                style: themeData.textTheme.bodyMedium?.copyWith(
                  color: _text.isEmpty
                      ? themeData.colorScheme.onSurfaceVariant
                      : themeData.colorScheme.onSurface,
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: Spacing.sm),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: themeData.textTheme.bodySmall?.copyWith(
                  color: themeData.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: Spacing.lg),
            Center(
              child: _ButtonMicro(record: _record, onTap: _tapMicro),
            ),
            const SizedBox(height: Spacing.sm),
            TextButton(onPressed: _cancel, child: const Text('Batal')),
            const SizedBox(height: Spacing.md),
            _ExampleSpeech(themeData: themeData),
          ],
        ),
      ),
    );
  }
}

/// Floating microphone button: the only control on the sound sheet.
class _ButtonMicro extends StatelessWidget {
  const _ButtonMicro({required this.record, required this.onTap});

  final bool record;
  final VoidCallback onTap;

  static const double _diameter = 76;

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final color = record
        ? themeData.colorScheme.error
        : themeData.colorScheme.primary;

    return Semantics(
      button: true,
      label: record ? 'Hentikan rekaman' : 'Mulai merekam',
      child: Material(
        color: color,
        shape: const CircleBorder(),
        elevation: 4,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: _diameter,
            height: _diameter,
            child: Icon(
              record ? Icons.graphic_eq : Icons.mic,
              size: 34,
              color: themeData.colorScheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Speech examples: patterns that the app recognizes.
///
/// Each example sits on its own card in larger letters, just so
/// can be read while recording — not crammed blocks of italicized text.
class _ExampleSpeech extends StatelessWidget {
  const _ExampleSpeech({required this.themeData});

  final ThemeData themeData;

  static const List<(String, List<String>)> _example = [
    (
      'Pengeluaran',
      [
        'beli jajan cakwe 7000 pake bank jago',
        'beli makan ayam sabana 15000 pake tunai',
        'bayar langganan Spotify 25000 pake bank jago',
      ],
    ),
    (
      'Pemasukan',
      [
        'nerima uang dari ayah 1000000 ke bank jago',
        'nerima uang makan punya teman 12000 ke tunai',
        'dapet uang saku 250000 ke bank jago',
      ],
    ),
    (
      'Transfer',
      [
        'transfer 50000 dari bank jago ke tunai',
        'transfer 12000 dari tunai ke BRI',
        '25000 ditransfer dari BRI ke bank jago',
        'dari bank jago ke tunai ditransfer 30000',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gayaExample = themeData.textTheme.bodyLarge?.copyWith(height: 1.35);
    final gayaGroup = themeData.textTheme.labelLarge?.copyWith(
      color: themeData.colorScheme.primary,
      letterSpacing: 0.6,
    );

    return Container(
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: themeData.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radii.sheet),
        border: Border.all(color: themeData.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.record_voice_over_outlined,
                size: 18,
                color: themeData.colorScheme.primary,
              ),
              const SizedBox(width: Spacing.sm),
              Text('Contoh ucapan', style: themeData.textTheme.titleSmall),
            ],
          ),
          for (final (group, example) in _example) ...[
            const SizedBox(height: Spacing.md),
            Text(group.toUpperCase(), style: gayaGroup),
            for (final c in example)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: Spacing.xs),
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                  vertical: Spacing.sm,
                ),
                decoration: BoxDecoration(
                  color: themeData.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: Text('“$c”', style: gayaExample),
              ),
          ],
          const SizedBox(height: Spacing.md),
          Text(
            'Jumlah, dompet, dan catatan terisi otomatis. Kategori dipilih '
            'dari nama yang kamu sebut, sisanya kamu tentukan sendiri.',
            style: themeData.textTheme.bodyMedium?.copyWith(
              color: themeData.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
