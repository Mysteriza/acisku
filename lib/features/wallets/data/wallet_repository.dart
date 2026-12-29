import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/app_log.dart';

/// Wallet access. The repository is the only door to the table.
class WalletRepository {
  WalletRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<Wallet>> watchActive() =>
      (_db.select(_db.wallets)
            ..where((t) => t.deletedAt.isNull() & t.archived.equals(false))
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              // Tie breaker: sequences can be twins (e.g. recovery results
              // backup or old data), and without this the card sequence can be
              // varies between readings.
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
          .watch();

  Stream<List<Wallet>> watchAll() =>
      (_db.select(_db.wallets)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
          .watch();

  Future<Wallet?> search(String id) => (_db.select(
    _db.wallets,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<String> save({
    String? id,
    required String name,
    required String type,
    required int initialBalance,
    required String icon,
    required int color,
  }) async {
    AppLog.instance.info(
      AppLogArea.action,
      'wallet_saved',
      fields: {'operation': id == null ? 'create' : 'update'},
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    final sortOrder = await _orderFollowing();

    if (id == null) {
      final fresh = _uuid.v4();
      await _db
          .into(_db.wallets)
          .insert(
            WalletsCompanion.insert(
              id: fresh,
              name: name,
              type: Value(type),
              initialBalance: Value(initialBalance),
              icon: Value(icon),
              color: Value(color),
              sortOrder: Value(sortOrder),
              createdAt: now,
              updatedAt: now,
            ),
          );
      return fresh;
    }

    await (_db.update(_db.wallets)..where((t) => t.id.equals(id))).write(
      WalletsCompanion(
        name: Value(name),
        type: Value(type),
        initialBalance: Value(initialBalance),
        icon: Value(icon),
        color: Value(color),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  /// Stores the order of wallet cards according to [ids], starting from 1.
  ///
  /// Entire write in one transaction: a half-finished sequence will
  /// makes cards in Home jump around when re-reading.
  Future<void> saveOrder(List<String> ids) async {
    AppLog.instance.info(
      AppLogArea.action,
      'wallet_order_saved',
      fields: {'count': ids.length},
    );
    await _db.transaction(() async {
      for (var i = 0; i < ids.length; i++) {
        await (_db.update(_db.wallets)..where((t) => t.id.equals(ids[i])))
            .write(WalletsCompanion(sortOrder: Value(i + 1)));
      }
    });
  }

  Future<int> _orderFollowing() async {
    final row = await _db.select(_db.wallets).get();
    if (row.isEmpty) return 0;
    return row.map((d) => d.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Soft delete. Transaction history remains intact and still counts on reports
  /// historical, but the wallet is missing from the new option.
  Future<void> delete(String id) async {
    AppLog.instance.info(AppLogArea.action, 'wallet_deleted');
    final now = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.wallets)..where((t) => t.id.equals(id))).write(
      WalletsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<int> amountTransaction(String walletId) async {
    final results = await _db
        .customSelect(
          'SELECT COUNT(*) AS transaction_count FROM transactions '
          'WHERE wallet_id = ? AND deleted_at IS NULL',
          variables: [Variable<String>(walletId)],
          readsFrom: {_db.transactions},
        )
        .getSingle();
    return results.read<int>('transaction_count');
  }
}
