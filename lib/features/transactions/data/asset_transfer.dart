import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/app_log.dart';
import '../../../core/errors/failure.dart';
import '../../goals/data/goal_repository.dart';
import 'transaction_repository.dart';

/// The kind of account that holds money in a transfer.
enum TransferAccountKind { wallet, savingGoal }

/// Reference to one wallet or savings target used by a transfer.
class TransferAccountRef {
  const TransferAccountRef.wallet(this.id) : kind = TransferAccountKind.wallet;
  const TransferAccountRef.savingGoal(this.id)
    : kind = TransferAccountKind.savingGoal;

  final TransferAccountKind kind;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is TransferAccountRef && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

/// One door for moving money between any two accounts.
///
/// Wallet to wallet is a transfer row; wallet to savings is a deposit; savings
/// to wallet is a withdrawal; savings to savings writes a paired contribution.
/// Every branch keeps the total balance invariant and the wallet balance only
/// changes when money actually enters or leaves a wallet.
class AssetTransferRepository {
  AssetTransferRepository(this._db)
    : _goals = GoalRepository(_db),
      _transactions = TransactionRepository(_db);

  final AppDatabase _db;
  final GoalRepository _goals;
  final TransactionRepository _transactions;

  Future<void> transfer({
    required TransferAccountRef from,
    required TransferAccountRef to,
    required int amount,
    String? note,
    required DateTime occurredAt,
  }) async {
    if (amount <= 0) {
      throw const TransferFailure('Nominal transfer harus lebih besar dari 0.');
    }
    if (from == to) {
      throw const TransferFailure('Akun asal dan tujuan harus berbeda.');
    }
    await _requireAccount(from);
    await _requireAccount(to);

    final cleanNote = note?.trim();
    final noteValue = cleanNote == null || cleanNote.isEmpty ? null : cleanNote;
    AppLog.instance.info(
      AppLogArea.action,
      'asset_transfer_saved',
      fields: {'source': from.kind.name, 'destination': to.kind.name},
    );

    switch ((from.kind, to.kind)) {
      case (TransferAccountKind.wallet, TransferAccountKind.wallet):
        await _transactions.saveTransfer(
          fromWalletId: from.id,
          toWalletId: to.id,
          amount: amount,
          note: noteValue,
          occurredAt: occurredAt,
        );
      case (TransferAccountKind.wallet, TransferAccountKind.savingGoal):
        await _goals.addFund(
          goalId: to.id,
          walletId: from.id,
          amount: amount,
          note: noteValue,
          occurredAt: occurredAt,
        );
      case (TransferAccountKind.savingGoal, TransferAccountKind.wallet):
        await _goals.withdrawFund(
          goalId: from.id,
          walletId: to.id,
          amount: amount,
          note: noteValue,
          occurredAt: occurredAt,
        );
      case (TransferAccountKind.savingGoal, TransferAccountKind.savingGoal):
        await _goals.transferFund(
          fromGoalId: from.id,
          toGoalId: to.id,
          amount: amount,
          note: noteValue,
          occurredAt: occurredAt,
        );
    }
  }

  Future<void> _requireAccount(TransferAccountRef account) async {
    switch (account.kind) {
      case TransferAccountKind.wallet:
        final row =
            await (_db.select(_db.wallets)..where(
                  (t) =>
                      t.id.equals(account.id) &
                      t.deletedAt.isNull() &
                      t.archived.equals(false),
                ))
                .getSingleOrNull();
        if (row == null) {
          throw const TransferFailure(
            'Dompet asal atau tujuan tidak ditemukan.',
          );
        }
      case TransferAccountKind.savingGoal:
        final row =
            await (_db.select(
                  _db.savingGoals,
                )..where((t) => t.id.equals(account.id) & t.deletedAt.isNull()))
                .getSingleOrNull();
        if (row == null) {
          throw const TransferFailure(
            'Target tabungan asal atau tujuan tidak ditemukan.',
          );
        }
    }
  }
}
