import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/daos/category_dao.dart';
import '../core/database/daos/product_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/result.dart';
import '../models/category.dart';
import 'repository_support.dart';

/// Product categories. Names are unique (ignoring case) among active ones.
/// Deleting is a soft delete that moves products to "Uncategorized".
class CategoryRepository {
  CategoryRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
    String Function()? newId,
    this.dao = const CategoryDao(),
    this.productDao = const ProductDao(),
  })  : _now = now ?? DateTime.now,
        _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final CategoryDao dao;
  final ProductDao productDao;
  final DateTime Function() _now;
  final String Function() _newId;

  Future<List<CategoryWithCount>> list() =>
      dao.listActiveWithCounts(database.db, ownerId);

  Future<Result<Category>> create(String name) => guardDb(() async {
        final clean = cleanName(name);
        if (!_validName(clean)) return const Err(AppFailure.invalidInput);
        if (await dao.activeNameExists(database.db, ownerId, clean)) {
          return const Err(AppFailure.duplicateName);
        }
        final now = _now();
        final category = Category(
          id: _newId(),
          ownerId: ownerId,
          name: clean,
          createdAt: now,
          updatedAt: now,
        );
        await dao.insert(database.db, category);
        changes.emit({AppTable.categories});
        return Ok(category);
      });

  Future<Result<Category>> rename(String id, String name) => guardDb(() async {
        final clean = cleanName(name);
        if (!_validName(clean)) return const Err(AppFailure.invalidInput);
        final current = await dao.findById(database.db, id);
        if (current == null || current.isDeleted) {
          return const Err(AppFailure.notFound);
        }
        if (current.name == clean) return Ok(current);
        if (await dao.activeNameExists(database.db, ownerId, clean,
            excludeId: id)) {
          return const Err(AppFailure.duplicateName);
        }
        final updated = current.copyWith(
          name: clean,
          updatedAt: _now(),
          sync: current.sync.edited(),
        );
        await dao.update(database.db, updated);
        changes.emit({AppTable.categories});
        return Ok(updated);
      });

  /// Soft-deletes the category and moves its products to "Uncategorized",
  /// both in one transaction. Returns how many products were moved.
  Future<Result<int>> delete(String id) => guardDb(() async {
        final moved = await database.transaction((txn) async {
          final current = await dao.findById(txn, id);
          if (current == null || current.isDeleted) return null;
          final now = _now();
          await dao.update(
            txn,
            current.copyWith(
              deletedAt: now,
              updatedAt: now,
              sync: current.sync.edited(),
            ),
          );
          return productDao.clearCategory(txn, id, now);
        });
        if (moved == null) return const Err(AppFailure.notFound);
        changes.emit({AppTable.categories, AppTable.products});
        return Ok(moved);
      });

  static bool _validName(String name) =>
      name.isNotEmpty && name.length <= AppConstants.categoryNameMax;
}
