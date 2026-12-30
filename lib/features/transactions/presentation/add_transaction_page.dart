import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/errors/failure.dart';
import '../../../core/format/format.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../core/widgets/delete_confirmation.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../../categories/presentation/category_page.dart';
import '../../goals/data/goal_repository.dart';
import '../../wallets/presentation/wallet_sheet.dart';
import '../data/asset_transfer.dart';
import '../data/transaction_repository.dart';
import 'widgets/transaction_account_section.dart';
import 'widgets/transaction_amount_field.dart';
import 'widgets/transaction_category_picker.dart';
import 'widgets/transaction_note_section.dart';
import 'widgets/transaction_transfer_section.dart';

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
    this.prefix,
    this.transferFromGoalId,
  });

  final String? transactionId;

  /// Initial entry for new transactions; ignored when modifying old transactions.
  final PrefixTransaction? prefix;

  /// Opens the transfer tab with this savings target already selected as source.
  final String? transferFromGoalId;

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

  /// Origin and destination accounts for transfer mode.
  TransferAccountRef? _fromAccount;
  TransferAccountRef? _toAccount;

  DateTime _time = DateTime.now();
  String _source = TransactionSource.manual;
  bool _busy = false;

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

  /// Transfers only require an amount and two different accounts.
  bool get _valid => _mode == ModeRecord.transfer
      ? _amountFilled &&
            _fromAccount != null &&
            _toAccount != null &&
            _fromAccount != _toAccount &&
            !_busy
      : _amountFilled && _sourceChosen && _categoryChosen && !_busy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focusNote.addListener(_momentFocusNote);
    if (widget.transactionId != null) _load();
    _usePrefix();
    if (widget.transactionId == null && widget.transferFromGoalId != null) {
      _mode = ModeRecord.transfer;
      _fromAccount = TransferAccountRef.savingGoal(widget.transferFromGoalId!);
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
      final note = _note.text.trim().isEmpty ? null : _note.text.trim();
      final moveAccount = _mode == ModeRecord.transfer;

      if (moveAccount) {
        final transferRepo = await ref.read(
          assetTransferRepositoryProvider.future,
        );
        await transferRepo.transfer(
          from: _fromAccount!,
          to: _toAccount!,
          amount: _value,
          note: note,
          occurredAt: _time,
        );
        AppLog.instance.info(AppLogArea.action, 'asset_transfer_saved');
      } else {
        final repo = await ref.read(transactionRepositoryProvider.future);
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
        // The nominal is deliberately not recorded: debug.log is a normal file,
        // while the financial records stay in the local database.
        AppLog.instance.info(
          AppLogArea.action,
          'transaction_saved',
          fields: {
            'operation': widget.transactionId == null ? 'create' : 'update',
            'type': _type,
          },
        );
      }
      await syncWidget(ref);

      if (!mounted) return;
      final message = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      if (moveAccount) {
        message.showSnackBar(
          const SnackBar(content: Text('Transfer tersimpan.')),
        );
      }
    } on AciskuFailure catch (e) {
      // The message from the data layer is in Indonesian and states the reason
      // (eg. remaining savings funds), so there is no need to change the general message.
      // The log only records the type: the message contains the amount of money, whereas
      // regular file debug.log (see AppLog.error).
      AppLog.instance.error(
        AppLogArea.action,
        'transaction_save_failed',
        error: e,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        setState(() => _busy = false);
      }
    } on Object catch (e, trace) {
      AppLog.instance.error(
        AppLogArea.action,
        'transaction_save_failed',
        error: e,
        trace: trace,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi gagal disimpan. Coba lagi.')),
        );
        setState(() => _busy = false);
      }
    }
  }

  /// Validates the filling chain before a category can be selected.
  void _chooseCategory(String id) {
    if (!_amountFilled) {
      _remind('Isi nominal dulu sebelum memilih kategori.');
      return;
    }
    if (!_sourceChosen) {
      _remind('Pilih sumber dana dulu, lalu kategori.');
      return;
    }
    setState(() => _categoryId = id);
  }

  /// Opens a searchable sheet with every category when the on-page grid is
  /// limited to the first few tiles.
  Future<void> _openAllCategories() async {
    if (!_amountFilled) {
      _remind('Isi nominal dulu sebelum memilih kategori.');
      return;
    }
    if (!_sourceChosen) {
      _remind('Pilih sumber dana dulu, lalu kategori.');
      return;
    }
    final type = _type;
    final all = [
      for (final k in ref.read(categoryAllProvider).value ?? const <Category>[])
        if (k.type == type) k,
    ];
    final chosen = await showCategoryPickerSheet(
      context,
      list: all,
      active: _categoryId,
    );
    if (chosen != null && mounted) setState(() => _categoryId = chosen);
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
        final walletRef = TransferAccountRef.wallet(fresh);
        if (_fromAccount == null) {
          _fromAccount = walletRef;
        } else if (_toAccount == null && _fromAccount != walletRef) {
          _toAccount = walletRef;
        }
      } else {
        _walletId = fresh;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    // One category list for the entire page, filtered by type below.
    final category = ref.watch(categoryAllProvider);
    final wallet = ref.watch(walletActiveProvider);
    // Savings targets can be an expense source and a transfer account.
    final savings = ref.watch(targetProvider).value ?? const <SavingsGoal>[];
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
        actions: widget.transactionId != null
            ? [
                IconButton(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Hapus transaksi',
                ),
              ]
            : null,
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
          TransactionAmountField(
            controller: _amount,
            onChanged: (value) => setState(() => _value = value),
          ),
          const SizedBox(height: Spacing.xl),
          if (_mode == ModeRecord.transfer)
            TransactionTransferForm(
              wallet: wallet,
              balanceWallet: balanceWallet,
              savings: savings,
              collectedByGoal: remainingSavings,
              from: _fromAccount,
              to: _toAccount,
              onFrom: (account) => setState(() {
                _fromAccount = account;
                if (_toAccount == account) _toAccount = null;
              }),
              onTo: (account) => setState(() => _toAccount = account),
              onCreateWallet: _createWallet,
            )
          else ...[
            TransactionSourceSelector(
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
            SectionHeading(
              title: 'Kategori',
              subtitle: _mode == ModeRecord.income
                  ? 'Pilih sumber pemasukan'
                  : 'Pilih jenis pengeluaran',
              icon: Icons.category_outlined,
            ),
            TransactionCategoryGrid(
              category: category,
              type: _type,
              activeId: _categoryId,
              onChoose: _chooseCategory,
              onMore: _openAllCategories,
              onCreate: _addCategory,
            ),
          ],
          const SizedBox(height: Spacing.xl),
          // The note + suggestion block is scrolled as one unit: scrolling
          // stops when the bottom edge of this block touches the edge of the viewport, so
          // suggestions remain visible without leaving empty space beneath them.
          TransactionNoteSection(
            key: _keyNote,
            controller: _note,
            focusNode: _focusNote,
            type: _mode == ModeRecord.transfer
                ? TransactionRepository.typeTransfer
                : _type,
            categoryId: _mode == ModeRecord.transfer ? null : _categoryId,
            listCategory: category.value ?? const [],
            onSelect: (text, categoryId) => setState(() {
              _note.text = text;
              // Categories are only filled in if one has not been selected yet.
              if (_categoryId == null && categoryId != null) {
                _categoryId = categoryId;
              }
            }),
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
