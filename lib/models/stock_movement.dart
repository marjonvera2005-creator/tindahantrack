import '../core/database/db_values.dart';
import 'enums.dart';

/// One change to a product's stock. Append-only: never edited or deleted.
class StockMovement {
  const StockMovement({
    required this.id,
    required this.ownerId,
    required this.productId,
    required this.type,
    required this.quantityChangeMilli,
    required this.previousQtyMilli,
    required this.newQtyMilli,
    this.unitCostCentavos,
    this.reason,
    this.saleId,
    required this.createdAt,
    this.syncStatus = SyncStatus.pending,
    this.syncError,
  });

  final String id;
  final String ownerId;
  final String productId;
  final MovementType type;

  /// Signed: +24000 for a restock of 24, -2000 for a sale of 2.
  final int quantityChangeMilli;
  final int previousQtyMilli;
  final int newQtyMilli;
  final int? unitCostCentavos;
  final String? reason;
  final String? saleId;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final String? syncError;

  Map<String, Object?> toRow() => {
        'id': id,
        'owner_id': ownerId,
        'product_id': productId,
        'movement_type': type.code,
        'quantity_change_milli': quantityChangeMilli,
        'previous_qty_milli': previousQtyMilli,
        'new_qty_milli': newQtyMilli,
        'unit_cost_centavos': unitCostCentavos,
        'reason': reason,
        'sale_id': saleId,
        'created_at': DbValues.ms(createdAt),
        'sync_status': syncStatus.code,
        'sync_error': syncError,
      };

  static StockMovement fromRow(Map<String, Object?> row) => StockMovement(
        id: row['id']! as String,
        ownerId: row['owner_id']! as String,
        productId: row['product_id']! as String,
        type: MovementType.fromCode(row['movement_type']! as String),
        quantityChangeMilli: row['quantity_change_milli']! as int,
        previousQtyMilli: row['previous_qty_milli']! as int,
        newQtyMilli: row['new_qty_milli']! as int,
        unitCostCentavos: row['unit_cost_centavos'] as int?,
        reason: row['reason'] as String?,
        saleId: row['sale_id'] as String?,
        createdAt: DbValues.date(row['created_at']),
        syncStatus: SyncStatus.fromCode(row['sync_status']! as String),
        syncError: row['sync_error'] as String?,
      );
}
