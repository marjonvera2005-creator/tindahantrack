import '../core/constants/app_constants.dart';
import '../core/database/db_values.dart';
import 'sync_fields.dart';

/// Store preferences (one row per owner). Synced.
class StoreSettings {
  const StoreSettings({
    required this.ownerId,
    required this.storeName,
    this.currencyCode = AppConstants.currencyCode,
    this.notifyLowStock = true,
    this.notifyOutOfStock = true,
    required this.createdAt,
    required this.updatedAt,
    this.sync = const SyncFields(),
  });

  final String ownerId;
  final String storeName;
  final String currencyCode;
  final bool notifyLowStock;
  final bool notifyOutOfStock;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncFields sync;

  StoreSettings copyWith({
    String? storeName,
    bool? notifyLowStock,
    bool? notifyOutOfStock,
    DateTime? updatedAt,
    SyncFields? sync,
  }) =>
      StoreSettings(
        ownerId: ownerId,
        storeName: storeName ?? this.storeName,
        currencyCode: currencyCode,
        notifyLowStock: notifyLowStock ?? this.notifyLowStock,
        notifyOutOfStock: notifyOutOfStock ?? this.notifyOutOfStock,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        sync: sync ?? this.sync,
      );

  Map<String, Object?> toRow() => {
        'owner_id': ownerId,
        'store_name': storeName,
        'currency_code': currencyCode,
        'notify_low_stock': DbValues.boolInt(notifyLowStock),
        'notify_out_of_stock': DbValues.boolInt(notifyOutOfStock),
        'created_at': DbValues.ms(createdAt),
        'updated_at': DbValues.ms(updatedAt),
        ...sync.toRow(),
      };

  static StoreSettings fromRow(Map<String, Object?> row) => StoreSettings(
        ownerId: row['owner_id']! as String,
        storeName: row['store_name']! as String,
        currencyCode: row['currency_code']! as String,
        notifyLowStock: DbValues.intBool(row['notify_low_stock']),
        notifyOutOfStock: DbValues.intBool(row['notify_out_of_stock']),
        createdAt: DbValues.date(row['created_at']),
        updatedAt: DbValues.date(row['updated_at']),
        sync: SyncFields.fromRow(row),
      );
}
