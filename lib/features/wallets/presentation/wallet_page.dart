import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/format/icons.dart';
import '../../../core/providers.dart';
import '../../../core/stream_providers.dart';
import '../../../core/theme/metrics.dart';
import '../../../core/widgets/components.dart';
import '../../../services/widget_bridge/widget_sync.dart';
import 'wallet_sheet.dart';

/// List of wallets in a customizable order.
///
/// The order here is the order of the cards in the balance row on Home: Total Balance
/// always first, then wallet following the order in which they are saved.
class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});

  Future<void> _openForm(
    BuildContext context, {
    Wallet? start,
    int balanceMomentThis = 0,
  }) => showFormWallet(
    context,
    start: start,
    balanceMomentThis: balanceMomentThis,
  );

  Future<void> _move(
    WidgetRef ref,
    List<Wallet> list,
    int previous,
    int fresh,
  ) async {
    // onReorderItem already adjusts the destination index after the old item is removed.
    if (fresh == previous) return;
    final sort = [...list];
    final moved = sort.removeAt(previous);
    sort.insert(fresh, moved);
    final repo = await ref.read(walletRepositoryProvider.future);
    await repo.saveOrder([for (final d in sort) d.id]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeData = Theme.of(context);
    final wallet = ref.watch(walletActiveProvider);
    final balance =
        ref.watch(balanceWalletProvider).value ?? const <WalletBalance>[];
    final map = {for (final s in balance) s.walletId: s.balance};

    return Scaffold(
      appBar: AppBar(title: const Text('Dompet')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(context),
        tooltip: 'Tambah dompet',
        child: const Icon(Icons.add),
      ),
      body: wallet.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Dompet tidak dapat dimuat.')),
        data: (list) {
          if (list.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: EmptySection(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Belum ada dompet',
                description:
                    'Dompet dipakai untuk mencatat ke mana uang masuk dan '
                    'keluar.',
                action: 'Buat dompet',
                onAction: () => _openForm(context),
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(
              Spacing.lg,
              Spacing.sm,
              Spacing.lg,
              Spacing.xxl + 64,
            ),
            buildDefaultDragHandles: false,
            itemCount: list.length,
            onReorderItem: (previous, fresh) =>
                _move(ref, list, previous, fresh),
            itemBuilder: (context, i) {
              final d = list[i];
              final balanceWallet = map[d.id] ?? d.initialBalance;
              return SwipeDelete(
                key: ValueKey(d.id),
                itemKey: ValueKey('dompet-${d.id}'),
                confirm: () async {
                  final repo = await ref.read(walletRepositoryProvider.future);
                  final amount = await repo.amountTransaction(d.id);
                  if (!context.mounted) return false;
                  return confirmDeleteWallet(
                    context,
                    amount,
                    balance: balanceWallet,
                  );
                },
                delete: () async {
                  final repo = await ref.read(walletRepositoryProvider.future);
                  await repo.delete(d.id);
                  await syncWidget(ref);
                },
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: Spacing.xs,
                  ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(d.color).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(Radii.control),
                    ),
                    child: Icon(
                      iconFrom(d.icon),
                      size: 20,
                      color: Color(d.color),
                    ),
                  ),
                  title: Text(d.name),
                  subtitle: Text(labelType(d.type)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatRupiah(balanceWallet),
                        style: themeData.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: Spacing.xs,
                            vertical: Spacing.sm,
                          ),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => _openForm(
                    context,
                    start: d,
                    balanceMomentThis: balanceWallet,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
