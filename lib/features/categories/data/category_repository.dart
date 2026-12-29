import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/debug/app_log.dart';

/// Category access. Default categories should not be deleted.
class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;
  static const Uuid _uuid = Uuid();

  Stream<List<Category>> watchAll() =>
      (_db.select(_db.categories)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.type),
              (t) => OrderingTerm.asc(t.sortOrder),
            ]))
          .watch();

  Future<String> save({
    String? id,
    required String name,
    required String type,
    required String icon,
    required int color,
  }) async {
    AppLog.instance.info(
      AppLogArea.action,
      'category_saved',
      fields: {'operation': id == null ? 'create' : 'update', 'type': type},
    );
    final now = DateTime.now().millisecondsSinceEpoch;

    if (id == null) {
      final fresh = _uuid.v4();
      await _db
          .into(_db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: fresh,
              name: name,
              type: type,
              icon: icon,
              color: color,
              sortOrder: Value(await _orderFollowing(type)),
              createdAt: now,
              updatedAt: now,
            ),
          );
      return fresh;
    }

    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name),
        icon: Value(icon),
        color: Value(color),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  Future<int> _orderFollowing(String type) async {
    final row = await (_db.select(
      _db.categories,
    )..where((t) => t.deletedAt.isNull() & t.type.equals(type))).get();
    if (row.isEmpty) return 0;
    return row.map((k) => k.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Category names must be unique per type among those that have not been removed.
  Future<bool> nameUsed(String name, String type, {String? exceptId}) async {
    final row =
        await (_db.select(_db.categories)..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.type.equals(type) &
                  t.name.lower().equals(name.toLowerCase()),
            ))
            .get();
    return row.any((k) => k.id != exceptId);
  }

  /// Delete categories, both built-in and user-defined.
  ///
  /// Deletion is soft: old transactions keep pointing to this row
  /// so history and reports remain unchanged, while categories disappear from
  /// new choice.
  Future<void> delete(String id) async {
    AppLog.instance.info(AppLogArea.action, 'category_deleted');
    final now = DateTime.now().millisecondsSinceEpoch;
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<int> amountTransaction(String categoryId) async {
    final results = await _db
        .customSelect(
          'SELECT COUNT(*) AS transaction_count FROM transactions '
          'WHERE category_id = ? AND deleted_at IS NULL',
          variables: [Variable<String>(categoryId)],
          readsFrom: {_db.transactions},
        )
        .getSingle();
    return results.read<int>('transaction_count');
  }
}
