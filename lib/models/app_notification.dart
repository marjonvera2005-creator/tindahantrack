import '../core/database/db_values.dart';
import 'enums.dart';
import 'sync_fields.dart';

/// A low-stock or out-of-stock alert kept in the in-app history. Synced.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.ownerId,
    required this.productId,
    required this.type,
    required this.message,
    required this.stockQtyMilli,
    this.isRead = false,
    required this.createdAt,
    required this.updatedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String productId;
  final NotificationType type;
  final String message;
  final int stockQtyMilli;
  final bool isRead;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncFields sync;

  Map<String, Object?> toRow() => {
        'id': id,
        'owner_id': ownerId,
        'product_id': productId,
        'notification_type': type.code,
        'message': message,
        'stock_qty_milli': stockQtyMilli,
        'is_read': DbValues.boolInt(isRead),
        'created_at': DbValues.ms(createdAt),
        'updated_at': DbValues.ms(updatedAt),
        ...sync.toRow(),
      };

  static AppNotification fromRow(Map<String, Object?> row) => AppNotification(
        id: row['id']! as String,
        ownerId: row['owner_id']! as String,
        productId: row['product_id']! as String,
        type: NotificationType.fromCode(row['notification_type']! as String),
        message: row['message']! as String,
        stockQtyMilli: row['stock_qty_milli']! as int,
        isRead: DbValues.intBool(row['is_read']),
        createdAt: DbValues.date(row['created_at']),
        updatedAt: DbValues.date(row['updated_at']),
        sync: SyncFields.fromRow(row),
      );
}
