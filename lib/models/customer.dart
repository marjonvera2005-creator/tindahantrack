import '../core/database/db_values.dart';
import 'sync_fields.dart';

/// Someone who buys on utang (listahan). Synced. Removed customers keep
/// their row ([deletedAt]) because their sales and payments point to it.
class Customer {
  const Customer({
    required this.id,
    required this.ownerId,
    required this.name,
    this.phone,
    this.note,
    this.creditLimitCentavos,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String name;
  final String? phone;
  final String? note;

  /// Optional: the app warns (does not block) above this balance.
  final int? creditLimitCentavos;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncFields sync;

  Customer copyWith({
    String? name,
    String? phone,
    bool clearPhone = false,
    String? note,
    bool clearNote = false,
    int? creditLimitCentavos,
    bool clearLimit = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncFields? sync,
  }) => Customer(
    id: id,
    ownerId: ownerId,
    name: name ?? this.name,
    phone: clearPhone ? null : (phone ?? this.phone),
    note: clearNote ? null : (note ?? this.note),
    creditLimitCentavos: clearLimit
        ? null
        : (creditLimitCentavos ?? this.creditLimitCentavos),
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt ?? this.deletedAt,
    sync: sync ?? this.sync,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'owner_id': ownerId,
    'name': name,
    'phone': phone,
    'note': note,
    'credit_limit_centavos': creditLimitCentavos,
    'created_at': DbValues.ms(createdAt),
    'updated_at': DbValues.ms(updatedAt),
    'deleted_at': DbValues.msOrNull(deletedAt),
    ...sync.toRow(),
  };

  static Customer fromRow(Map<String, Object?> r) => Customer(
    id: r['id']! as String,
    ownerId: r['owner_id']! as String,
    name: r['name']! as String,
    phone: r['phone'] as String?,
    note: r['note'] as String?,
    creditLimitCentavos: r['credit_limit_centavos'] as int?,
    createdAt: DbValues.date(r['created_at']),
    updatedAt: DbValues.date(r['updated_at']),
    deletedAt: DbValues.dateOrNull(r['deleted_at']),
    sync: SyncFields.fromRow(r),
  );
}

/// Money a customer paid towards their utang. A mistake is voided, never
/// deleted, so the history stays complete.
class CustomerPayment {
  const CustomerPayment({
    required this.id,
    required this.ownerId,
    required this.customerId,
    required this.amountCentavos,
    this.note,
    required this.paidAt,
    this.voidedAt,
    required this.createdAt,
    required this.updatedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String customerId;
  final int amountCentavos;
  final String? note;
  final DateTime paidAt;
  final DateTime? voidedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncFields sync;

  bool get isVoided => voidedAt != null;

  CustomerPayment voided(DateTime at) => CustomerPayment(
    id: id,
    ownerId: ownerId,
    customerId: customerId,
    amountCentavos: amountCentavos,
    note: note,
    paidAt: paidAt,
    voidedAt: at,
    createdAt: createdAt,
    updatedAt: at,
    sync: sync.edited(),
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'owner_id': ownerId,
    'customer_id': customerId,
    'amount_centavos': amountCentavos,
    'note': note,
    'paid_at': DbValues.ms(paidAt),
    'voided_at': DbValues.msOrNull(voidedAt),
    'created_at': DbValues.ms(createdAt),
    'updated_at': DbValues.ms(updatedAt),
    ...sync.toRow(),
  };

  static CustomerPayment fromRow(Map<String, Object?> r) => CustomerPayment(
    id: r['id']! as String,
    ownerId: r['owner_id']! as String,
    customerId: r['customer_id']! as String,
    amountCentavos: r['amount_centavos']! as int,
    note: r['note'] as String?,
    paidAt: DbValues.date(r['paid_at']),
    voidedAt: DbValues.dateOrNull(r['voided_at']),
    createdAt: DbValues.date(r['created_at']),
    updatedAt: DbValues.date(r['updated_at']),
    sync: SyncFields.fromRow(r),
  );
}

/// A customer and what they owe now.
class CustomerWithBalance {
  const CustomerWithBalance(this.customer, this.balanceCentavos);
  final Customer customer;
  final int balanceCentavos;

  bool get overLimit {
    final limit = customer.creditLimitCentavos;
    return limit != null && balanceCentavos > limit;
  }
}

/// One line in a customer's utang history: a sale on utang or a payment.
class UtangEntry {
  const UtangEntry.sale({
    required this.at,
    required this.amountCentavos,
    required String this.saleId,
    required String this.transactionNo,
    required this.cancelled,
    this.paidCash = false,
  }) : payment = null;

  UtangEntry.payment(CustomerPayment this.payment)
    : at = payment.paidAt,
      amountCentavos = payment.amountCentavos,
      saleId = null,
      transactionNo = null,
      cancelled = payment.isVoided,
      paidCash = false;

  final DateTime at;
  final int amountCentavos;
  final String? saleId;
  final String? transactionNo;
  final CustomerPayment? payment;

  /// A reversed sale or a voided payment (shown crossed out).
  final bool cancelled;

  /// A purchase paid in cash: shown in the history, not owed.
  final bool paidCash;

  bool get isSale => saleId != null;
}

/// Home card numbers.
class UtangSummary {
  const UtangSummary({
    required this.totalCentavos,
    required this.customersOwing,
    required this.collectedTodayCentavos,
  });

  final int totalCentavos;
  final int customersOwing;
  final int collectedTodayCentavos;
}
