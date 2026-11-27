import '../core/database/db_values.dart';
import '../core/utils/money.dart';
import 'enums.dart';
import 'sync_fields.dart';

/// A recorded sale. Never deleted; a mistake is fixed by reversing it.
class Sale {
  const Sale({
    required this.id,
    required this.ownerId,
    required this.transactionNo,
    required this.transactionAt,
    required this.totalCentavos,
    this.amountReceivedCentavos,
    this.changeCentavos,
    required this.itemCount,
    this.source = SaleSource.saleForm,
    this.paymentMethod = PaymentMethod.cash,
    this.customerId,
    this.staffId,
    this.status = SaleStatus.completed,
    this.reversedAt,
    this.reversalReason,
    required this.createdAt,
    required this.updatedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String transactionNo;
  final DateTime transactionAt;
  final int totalCentavos;
  final int? amountReceivedCentavos;
  final int? changeCentavos;
  final int itemCount;
  final SaleSource source;

  /// Cash, or utang for [customerId] (listahan).
  final PaymentMethod paymentMethod;
  final String? customerId;

  /// The staff member who recorded it; null when the owner did.
  final String? staffId;
  final SaleStatus status;
  final DateTime? reversedAt;
  final String? reversalReason;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncFields sync;

  bool get isReversed => status == SaleStatus.reversed;

  /// Marks the sale reversed (the only edit a sale ever gets).
  Sale reversed({
    required DateTime at,
    required String reason,
  }) =>
      Sale(
        id: id,
        ownerId: ownerId,
        transactionNo: transactionNo,
        transactionAt: transactionAt,
        totalCentavos: totalCentavos,
        amountReceivedCentavos: amountReceivedCentavos,
        changeCentavos: changeCentavos,
        itemCount: itemCount,
        source: source,
        paymentMethod: paymentMethod,
        customerId: customerId,
        staffId: staffId,
        status: SaleStatus.reversed,
        reversedAt: at,
        reversalReason: reason,
        createdAt: createdAt,
        updatedAt: at,
        sync: sync.edited(),
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'owner_id': ownerId,
        'transaction_no': transactionNo,
        'transaction_at': DbValues.ms(transactionAt),
        'total_centavos': totalCentavos,
        'amount_received_centavos': amountReceivedCentavos,
        'change_centavos': changeCentavos,
        'item_count': itemCount,
        'source': source.code,
        'payment_method': paymentMethod.code,
        'customer_id': customerId,
        'staff_id': staffId,
        'status': status.code,
        'reversed_at': DbValues.msOrNull(reversedAt),
        'reversal_reason': reversalReason,
        'created_at': DbValues.ms(createdAt),
        'updated_at': DbValues.ms(updatedAt),
        ...sync.toRow(),
      };

  static Sale fromRow(Map<String, Object?> row) => Sale(
        id: row['id']! as String,
        ownerId: row['owner_id']! as String,
        transactionNo: row['transaction_no']! as String,
        transactionAt: DbValues.date(row['transaction_at']),
        totalCentavos: row['total_centavos']! as int,
        amountReceivedCentavos: row['amount_received_centavos'] as int?,
        changeCentavos: row['change_centavos'] as int?,
        itemCount: row['item_count']! as int,
        source: SaleSource.fromCode(row['source']! as String),
        paymentMethod: PaymentMethod.fromCode(row['payment_method'] as String?),
        customerId: row['customer_id'] as String?,
        staffId: row['staff_id'] as String?,
        status: SaleStatus.fromCode(row['status']! as String),
        reversedAt: DbValues.dateOrNull(row['reversed_at']),
        reversalReason: row['reversal_reason'] as String?,
        createdAt: DbValues.date(row['created_at']),
        updatedAt: DbValues.date(row['updated_at']),
        sync: SyncFields.fromRow(row),
      );
}

/// One product line in a sale. Keeps the name, unit, price and cost as they
/// were at the moment of sale, so later product edits never change history.
class SaleItem {
  const SaleItem({
    required this.id,
    required this.saleId,
    required this.ownerId,
    required this.productId,
    required this.productNameSnapshot,
    required this.unitSnapshot,
    required this.quantityMilli,
    required this.unitPriceCentavos,
    required this.unitCostCentavos,
    required this.subtotalCentavos,
    required this.createdAt,
  });

  final String id;
  final String saleId;
  final String ownerId;
  final String productId;
  final String productNameSnapshot;
  final ProductUnit unitSnapshot;
  final int quantityMilli;
  final int unitPriceCentavos;
  final int unitCostCentavos;
  final int subtotalCentavos;
  final DateTime createdAt;

  /// What these items cost the store (same rounding as line totals).
  int get costCentavos => Money.lineTotal(unitCostCentavos, quantityMilli);

  int get profitCentavos => subtotalCentavos - costCentavos;

  Map<String, Object?> toRow() => {
        'id': id,
        'sale_id': saleId,
        'owner_id': ownerId,
        'product_id': productId,
        'product_name_snapshot': productNameSnapshot,
        'unit_snapshot': unitSnapshot.code,
        'quantity_milli': quantityMilli,
        'unit_price_centavos': unitPriceCentavos,
        'unit_cost_centavos': unitCostCentavos,
        'subtotal_centavos': subtotalCentavos,
        'created_at': DbValues.ms(createdAt),
      };

  static SaleItem fromRow(Map<String, Object?> row) => SaleItem(
        id: row['id']! as String,
        saleId: row['sale_id']! as String,
        ownerId: row['owner_id']! as String,
        productId: row['product_id']! as String,
        productNameSnapshot: row['product_name_snapshot']! as String,
        unitSnapshot: ProductUnit.fromCode(row['unit_snapshot']! as String),
        quantityMilli: row['quantity_milli']! as int,
        unitPriceCentavos: row['unit_price_centavos']! as int,
        unitCostCentavos: row['unit_cost_centavos']! as int,
        subtotalCentavos: row['subtotal_centavos']! as int,
        createdAt: DbValues.date(row['created_at']),
      );
}
