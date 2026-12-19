import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import '../data/balance_adjustment.dart';

/// Opens the wallet form in the bottom sheet.
///
/// Used from the Wallet page, from the wallet card on Home, and from forms
/// Add Transaction when there is no wallet at all.
///
/// Returns the newly saved wallet ID, so the caller can go directly
/// select it — the user does not need to search for the wallet he just created.
Future<String?> showFormWallet(
  BuildContext context, {
  Wallet? start,
  int balanceMomentThis = 0,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        FormWallet(start: start, balanceMomentThis: balanceMomentThis),
  );
}

/// Confirm wallet deletion, used from swipe-delete or from sheet
/// change the wallet so that the sentence is always the same.
///
/// The effect on money is called what it is: this wallet balance comes out of
/// Total Balance, while the transactions remain saved. Previously this message
/// only mentions the transaction amount, so the balance can change without
/// conscious users.
Future<bool> confirmDeleteWallet(
  BuildContext context,
  int amount, {
  int balance = 0,
}) {
  final part = <String>[
    if (amount > 0)
      'Dompet ini punya $amount transaksi; transaksinya tetap tersimpan tetapi tidak lagi dihitung.',
    if (balance != 0)
      'Saldo ${formatRupiah(balance)} ikut keluar dari Total Saldo.',
    if (amount == 0 && balance == 0) 'Dompet ini akan dihapus dari daftar.',
  ];

  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus dompet?'),
      content: Text(part.join(' ')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  ).then((nilai) => nilai == true);
}

/// Add/change wallet form.
class FormWallet extends ConsumerStatefulWidget {
  const FormWallet({super.key, this.start, this.balanceMomentThis = 0});

  final Wallet? start;

  /// The calculated balance from the transaction. For new wallets the value is 0.
  final int balanceMomentThis;

  @override
  ConsumerState<FormWallet> createState() => _FormWalletState();
}

class _FormWalletState extends ConsumerState<FormWallet> {
  late final TextEditingController _name;
  late final TextEditingController _balance;
  late String _type;
  late String _icon;
  late int _color;
  bool _busy = false;
  bool _iconOpen = false;
  bool _colorOpen = false;

  bool get _baru => widget.start == null;

  /// Current wallet balance according to the database.
  ///
  /// Read from the stream, not from values captured when the sheet is opened:
  /// Other writing can be included in between (bank notification, recovery
  /// reserve), and the difference instructions must state the difference that **will**
  /// noted, not those that are no longer valid.
  int get _balanceNow {
    if (_baru) return 0;
    final list = ref.watch(balanceWalletProvider).value;
    if (list == null) return widget.balanceMomentThis;
    final id = widget.start!.id;
    for (final s in list) {
      if (s.walletId == id) return s.balance;
    }
    return widget.balanceMomentThis;
  }

  @override
  void initState() {
    super.initState();
    final start = widget.start;
    _name = TextEditingController(text: start?.nama ?? '');
    // Existing wallets start from the current balance, not the initial balance,
    // so that the numbers that appear are the same as those that appear on the Home card.
    final balanceStartStuffing = _baru ? 0 : widget.balanceMomentThis;
    _balance = TextEditingController(
      text: balanceStartStuffing == 0
          ? ''
          : formatRupiah(balanceStartStuffing, withSymbol: false),
    );
    _type = start?.tipe ?? WalletType.cash;
    _icon = start?.ikon ?? 'wallet';
    _color = start?.warna ?? 0xFF1E6B4E;
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final nama = _name.text.trim();
    if (nama.isEmpty || _busy) return;
    setState(() => _busy = true);

    final balanceStuffing = parseRupiah(_balance.text) ?? 0;
    // What is sent is the **destination** balance. The difference is calculated inside
    // database transactions from the actual balance, so that the numbers are typed
    // the user actually becomes the final balance — not the sum of the
    // old numbers that may be stale.
    final store = await ref.read(adjustmentBalanceProvider.future);
    final id = await store.save(
      id: widget.start?.id,
      nama: nama,
      tipe: _type,
      balanceDestination: balanceStuffing,
      ikon: _icon,
      warna: _color,
    );
    await syncWidget(ref);

    // The ID is returned so that the caller can immediately select this wallet.
    if (mounted) Navigator.of(context).pop(id);
  }

  Future<void> _delete() async {
    final repo = await ref.read(walletRepositoryProvider.future);
    final amount = await repo.amountTransaction(widget.start!.id);
    if (!mounted) return;

    final yakin = await confirmDeleteWallet(
      context,
      amount,
      balance: _balanceNow,
    );
    if (!yakin) return;
    await repo.delete(widget.start!.id);
    await syncWidget(ref);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
              _baru ? 'Dompet baru' : 'Ubah dompet',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.lg),
            TextField(
              controller: _name,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Nama dompet'),
            ),
            const SizedBox(height: Spacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _type,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jenis dompet'),
              items: [
                for (final t in labelTypeWallet.keys)
                  DropdownMenuItem(value: t, child: Text(labelType(t))),
              ],
              onChanged: (nilai) {
                if (nilai != null) setState(() => _type = nilai);
              },
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _balance,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              decoration: InputDecoration(
                labelText: _baru ? 'Saldo awal' : 'Saldo saat ini',
              ),
            ),
            // The explanation is put as its own text, not `helperText`:
            // helperText is just one line and cuts the sentence to
            // "…History". Here the free text goes down to the next line.
            if (!_baru)
              Padding(
                padding: const EdgeInsets.only(top: Spacing.xs),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _balance,
                  builder: (context, nilai, _) {
                    final difference =
                        (parseRupiah(nilai.text) ?? 0) - _balanceNow;
                    return Text(
                      difference == 0
                          ? 'Saldo tidak berubah, jadi tidak ada yang dicatat.'
                          : 'Selisih ${formatRupiahMarked(difference.abs(), income: difference > 0)} '
                                'dicatat sebagai transaksi '
                                '${AdjustmentBalance.label}.',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: Spacing.lg),
            PartFold(
              title: 'Ikon',
              summary: 'Ketuk untuk memilih',
              preview: PlotIcon(
                ikon: _icon,
                active: true,
                onTap: () => setState(() => _iconOpen = !_iconOpen),
              ),
              open: _iconOpen,
              onToggle: () => setState(() => _iconOpen = !_iconOpen),
              child: SelectorIcon(
                active: _icon,
                onSelect: (nama) => setState(() {
                  _icon = nama;
                  _iconOpen = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            PartFold(
              title: 'Warna',
              summary: hexColor(_color),
              preview: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(_color),
                  shape: BoxShape.circle,
                  border: Border.all(color: tema.colorScheme.outline),
                ),
              ),
              open: _colorOpen,
              onToggle: () => setState(() => _colorOpen = !_colorOpen),
              child: SelectorColor(
                active: _color,
                onSelect: (warna) => setState(() {
                  _color = warna;
                  _colorOpen = false;
                }),
              ),
            ),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Menyimpan…' : 'Simpan'),
            ),
            if (!_baru)
              TextButton(
                onPressed: _busy ? null : _delete,
                child: Text(
                  'Hapus dompet',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
