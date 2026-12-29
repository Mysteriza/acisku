import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../../core/format/rupiah_input_formatter.dart';
import '../../../core/providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';

/// Short interactive onboarding for fresh installs after skipping restore.
///
/// Creates the first wallet and, when the user keeps the optional sample
/// transaction enabled, one editable example expense so the user immediately
/// sees how a recorded transaction looks. Nothing is created silently: the
/// user can change the name, balance, amount, note, turn the sample off, or
/// skip the whole step.
class StarterPage extends ConsumerStatefulWidget {
  const StarterPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<StarterPage> createState() => _StarterPageState();
}

class _StarterPageState extends ConsumerState<StarterPage> {
  final _name = TextEditingController(text: 'Dompet Utama');
  final _balance = TextEditingController();
  final _sampleAmount = TextEditingController(
    text: formatRupiah(25000, withSymbol: false),
  );
  final _sampleNote = TextEditingController(text: 'Makan siang');

  bool _withSample = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _skipIfAlreadyHasWallet();
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    _sampleAmount.dispose();
    _sampleNote.dispose();
    super.dispose();
  }

  Future<void> _skipIfAlreadyHasWallet() async {
    try {
      final repo = await ref.read(walletRepositoryProvider.future);
      final existing = await repo.watchActive().first;
      if (!mounted) return;
      if (existing.isNotEmpty) {
        widget.onDone();
        return;
      }
    } on Object {
      // A read failure should not block the user; the form still validates.
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Nama dompet wajib diisi.');
      return;
    }
    final initialBalance = parseRupiah(_balance.text) ?? 0;
    final sampleAmount = parseRupiah(_sampleAmount.text) ?? 0;
    if (_withSample && sampleAmount <= 0) {
      setState(() => _error = 'Nominal transaksi contoh harus lebih dari nol.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final categoryId = _withSample ? await _sampleCategoryId() : null;
      final wallets = await ref.read(walletRepositoryProvider.future);
      final walletId = await wallets.save(
        name: name,
        type: 'cash',
        initialBalance: initialBalance,
        icon: 'wallet',
        color: 0xFF1E6B4E,
      );

      if (_withSample && categoryId != null) {
        final transactions = await ref.read(
          transactionRepositoryProvider.future,
        );
        await transactions.save(
          type: TransactionType.expense,
          amount: sampleAmount,
          walletId: walletId,
          categoryId: categoryId,
          note: _sampleNote.text.trim().isEmpty
              ? null
              : _sampleNote.text.trim(),
          occurredAt: DateTime.now(),
        );
      }
      if (!mounted) return;
      widget.onDone();
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Gagal menyiapkan data awal. Coba lagi.';
      });
    }
  }

  Future<String?> _sampleCategoryId() async {
    final repo = await ref.read(categoryRepositoryProvider.future);
    final all = await repo.watchAll().first;
    final expenses = [
      for (final category in all)
        if (category.type == TransactionType.expense) category,
    ];
    if (expenses.isEmpty) return null;
    for (final category in expenses) {
      if (category.name == 'Makan & Minum') return category.id;
    }
    return expenses.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Spacing.lg),
          children: [
            const SizedBox(height: Spacing.lg),
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: themeData.colorScheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 28,
                  color: themeData.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: Spacing.lg),
            Text(
              'Siapkan dompet pertama',
              textAlign: TextAlign.center,
              style: themeData.textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              'Buat satu dompet untuk mulai mencatat. Semua isian bisa diubah '
              'sekarang atau nanti.',
              textAlign: TextAlign.center,
              style: themeData.textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.xl),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nama dompet'),
            ),
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _balance,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                const RupiahInputFormatter(),
              ],
              decoration: const InputDecoration(
                labelText: 'Saldo awal (opsional)',
                hintText: '0',
                prefixText: 'Rp',
              ),
            ),
            const SizedBox(height: Spacing.lg),
            SoftCard(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.xs,
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _withSample,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _withSample = value),
                title: const Text('Buat transaksi contoh'),
                subtitle: const Text(
                  'Satu pengeluaran kecil supaya langsung terlihat di Beranda.',
                ),
              ),
            ),
            if (_withSample) ...[
              const SizedBox(height: Spacing.md),
              TextField(
                controller: _sampleAmount,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  const RupiahInputFormatter(),
                ],
                decoration: const InputDecoration(
                  labelText: 'Nominal transaksi contoh',
                  prefixText: 'Rp',
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextField(
                controller: _sampleNote,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Catatan transaksi contoh',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: Spacing.sm),
              Text(
                _error!,
                style: themeData.textTheme.bodySmall?.copyWith(
                  color: themeData.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: Spacing.lg),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(Spacing.targetTouch),
              ),
              child: Text(_busy ? 'Menyiapkan…' : 'Mulai mencatat'),
            ),
            const SizedBox(height: Spacing.sm),
            TextButton(
              onPressed: _busy ? null : widget.onDone,
              child: const Text('Lewati, buat dompet nanti'),
            ),
          ],
        ),
      ),
    );
  }
}
