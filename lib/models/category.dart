import '../core/database/db_values.dart';
import 'sync_fields.dart';

/// Product group such as "Drinks". Soft-deleted, never removed. Synced.
class Category {
  const Category({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncFields sync;

  bool get isDeleted => deletedAt != null;

  Category copyWith({
    String? name,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncFields? sync,
  }) =>
      Category(
        id: id,
        ownerId: ownerId,
        name: name ?? this.name,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        sync: sync ?? this.sync,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'owner_id': ownerId,
        'name': name,
        'created_at': DbValues.ms(createdAt),
        'updated_at': DbValues.ms(updatedAt),
        'deleted_at': DbValues.msOrNull(deletedAt),
        ...sync.toRow(),
      };

  static Category fromRow(Map<String, Object?> row) => Category(
        id: row['id']! as String,
        ownerId: row['owner_id']! as String,
        name: row['name']! as String,
        createdAt: DbValues.date(row['created_at']),
        updatedAt: DbValues.date(row['updated_at']),
        deletedAt: DbValues.dateOrNull(row['deleted_at']),
        sync: SyncFields.fromRow(row),
      );
}

/// A category with how many active products it holds.
class CategoryWithCount {
  const CategoryWithCount(this.category, this.productCount);
  final Category category;
  final int productCount;
}
