import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/seed.dart';
import '../../../core/db/tables.dart';
import '../../../core/format/format.dart';
import '../../transactions/data/transaction_repository.dart';
import 'wallet_repository.dart';

/// Save the wallet while recording the balance difference as a transaction.
///
/// Wallet balance is calculated from `initial_balance` plus transactions. Setting balance
/// without a trace means money increases or decreases without any reason
/// read later — violates project data rules. This class closes that:
/// the difference is entered as one transaction labeled adjustment, complete with
/// sign and amount.
class AdjustmentBalance {
  AdjustmentBalance(this._db);

  final AppDatabase _db;

  /// Adjustment transaction record prefix.
  ///
  /// The same as the category name so that one thing doesn't have two names
  /// different on the same screen.
  static const String label = categoryUpdateBalance;

  /// Adjustment transaction note: balance **before** shifted.
  ///
  /// The direction and magnitude of the shift are not written here because of the transaction line
  /// already displays it itself (the amount is marked on the right). Which doesn't exist yet
  /// in that line is precisely the starting point, so the note fills in that part:
  /// "Good · from Rp. 1,000,000" with "+Rp. 250,000" on the right is immediately readable
  /// as the old balance and the difference. Just write down the amount again
  /// repeats numbers that have been seen.
  static String noteFor(int balanceBefore) =>
      'dari ${formatRupiah(balanceBefore)}';

  /// The category in which the adjustment is recorded: "Balance Update" on that type
  /// appropriate, then "Other", then any category of that type.
  ///
  /// `null` means the type has no category at all; transaction no
  /// can be created without a category, so the caller must choose a backup path.
  Future<String?> categoryFor(String type) async {
    for (final name in const [categoryUpdateBalance, 'Lainnya']) {
      final suitable =
          await (_db.select(_db.categories)..where(
                (t) =>
                    t.type.equals(type) &
                    t.name.equals(name) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (suitable != null) return suitable.id;
    }

    final other =
        await (_db.select(_db.categories)
              ..where((t) => t.type.equals(type) & t.deletedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    return other?.id;
  }

  /// Save the wallet and, if the balance shifts, record the difference as
  /// one transaction — both in one database transaction.
  ///
  /// [Goal balance] is the user's **desired** balance, not the difference.
  /// The difference is calculated in the transaction from the actual balance, due to figures
  /// what the UI reads when the sheet is opened can be stale: the bank notification
  /// entering in between makes `balanceDestination − oldBalance` no longer equal to
  /// the change that must be recorded. Previously the difference came from the UI, and the results
  /// the balance stops right at the number the user types in — without any message.
  ///
  /// The new wallet does not record transactions: the initial balance is indeed the opening balance,
  /// not a shift.
  Future<String> save({
    String? id,
    required String name,
    required String type,
    required int balanceDestination,
    required String icon,
    required int color,
    DateTime? time,
  }) async {
    final wallet = WalletRepository(_db);
    final transaction = TransactionRepository(_db);

    late String idWallet;
    await _db.transaction(() async {
      final fresh = id == null;
      final balanceNow = fresh ? 0 : await _db.balanceWallet(id);
      final difference = fresh ? 0 : balanceDestination - balanceNow;

      final typeTransaction = difference >= 0
          ? TransactionType.income
          : TransactionType.expense;
      final category = difference == 0
          ? null
          : await categoryFor(typeTransaction);

      // `initial_balance` is only shifted if there is no category to record in
      // the difference. If it is shifted while the transaction is being recorded, the difference is the same
      // counted twice.
      final int initialBalance;
      if (fresh) {
        initialBalance = balanceDestination;
      } else {
        final saved = await (_db.select(
          _db.wallets,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        final oldStart = saved?.initialBalance ?? 0;
        initialBalance = category == null ? oldStart + difference : oldStart;
      }

      idWallet = await wallet.save(
        id: id,
        name: name,
        type: type,
        initialBalance: initialBalance,
        icon: icon,
        color: color,
      );

      if (category == null) return;
      await transaction.save(
        type: typeTransaction,
        amount: difference.abs(),
        walletId: idWallet,
        categoryId: category,
        note: noteFor(balanceNow),
        source: TransactionSource.adjustment,
        occurredAt: time ?? DateTime.now(),
      );
    });
    return idWallet;
  }
}
