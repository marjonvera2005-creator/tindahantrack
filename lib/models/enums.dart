/// Units a product can be sold in.
///
/// [code] is the value stored in SQLite and Supabase. Do not rename codes.
enum ProductUnit {
  piece('pc', 'pc', 'pcs', allowsDecimal: false),
  pack('pack', 'pack', 'packs', allowsDecimal: false),
  bottle('bottle', 'bottle', 'bottles', allowsDecimal: false),
  box('box', 'box', 'boxes', allowsDecimal: false),
  sachet('sachet', 'sachet', 'sachets', allowsDecimal: false),
  kilogram('kg', 'kg', 'kg', allowsDecimal: true),
  gram('g', 'g', 'g', allowsDecimal: true);

  const ProductUnit(
    this.code,
    this.singular,
    this.plural, {
    required this.allowsDecimal,
  });

  final String code;
  final String singular;
  final String plural;

  /// Only weight units accept decimal quantities (up to 3 places).
  final bool allowsDecimal;

  /// "1 pc", "2 pcs", "1.5 kg".
  String labelFor({required bool isOne}) => isOne ? singular : plural;

  static ProductUnit fromCode(String code) => ProductUnit.values.firstWhere(
        (u) => u.code == code,
        orElse: () => throw ArgumentError.value(code, 'code', 'Unknown unit'),
      );
}

/// Stock level of an active product. See docs/PHASE-1-PLAN.md section 6.1.
enum StockState { available, low, out }

/// Why stock changed. Stored as the uppercase name.
enum MovementType {
  sale('SALE'),
  restock('RESTOCK'),
  adjustment('ADJUSTMENT'),
  saleReversal('SALE_REVERSAL');

  const MovementType(this.code);
  final String code;

  static MovementType fromCode(String code) =>
      MovementType.values.firstWhere((t) => t.code == code);
}

enum SaleStatus {
  completed('completed'),
  reversed('reversed');

  const SaleStatus(this.code);
  final String code;

  static SaleStatus fromCode(String code) =>
      SaleStatus.values.firstWhere((s) => s.code == code);
}

enum ProductStatus {
  active('active'),
  archived('archived');

  const ProductStatus(this.code);
  final String code;

  static ProductStatus fromCode(String code) =>
      ProductStatus.values.firstWhere((s) => s.code == code);
}

/// Where a sale was recorded from.
/// How a sale was paid. Utang sales belong to a customer.
enum PaymentMethod {
  cash('cash'),
  utang('utang');

  const PaymentMethod(this.code);
  final String code;

  static PaymentMethod fromCode(String? code) =>
      code == 'utang' ? PaymentMethod.utang : PaymentMethod.cash;
}

enum SaleSource {
  saleForm('sale_form'),

  /// Reduce stock with the reason "Sold to customer".
  reduceStock('reduce_stock');

  const SaleSource(this.code);
  final String code;

  static SaleSource fromCode(String code) =>
      SaleSource.values.firstWhere((s) => s.code == code);
}

enum NotificationType {
  lowStock('LOW_STOCK'),
  outOfStock('OUT_OF_STOCK');

  const NotificationType(this.code);
  final String code;

  static NotificationType fromCode(String code) =>
      NotificationType.values.firstWhere((t) => t.code == code);
}

/// Upload state of a local row.
enum SyncStatus {
  pending('pending'),
  synced('synced'),
  failed('failed');

  const SyncStatus(this.code);
  final String code;

  static SyncStatus fromCode(String code) =>
      SyncStatus.values.firstWhere((s) => s.code == code);
}
