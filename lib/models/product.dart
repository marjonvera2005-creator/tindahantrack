import '../core/database/db_values.dart';
import '../core/utils/stock_state.dart';
import 'enums.dart';
import 'sync_fields.dart';

/// A product the store sells. Archived instead of deleted. Synced.
///
/// [stockQtyMilli] is never edited directly after creation: it changes only
/// through stock movements (restock, reduce, sale, reversal).
class Product {
  const Product({
    required this.id,
    required this.ownerId,
    this.categoryId,
    required this.name,
    required this.unit,
    this.purchasePriceCentavos = 0,
    required this.sellingPriceCentavos,
    this.stockQtyMilli = 0,
    this.minStockMilli = 0,
    this.imagePath,
    this.barcode,
    this.packName,
    this.packSizeMilli,
    this.packPriceCentavos,
    this.status = ProductStatus.active,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String? categoryId;
  final String name;
  final ProductUnit unit;
  final int purchasePriceCentavos;
  final int sellingPriceCentavos;
  final int stockQtyMilli;
  final int minStockMilli;
  final String? imagePath;

  /// Printed barcode (EAN, UPC, QR...), scanned with the camera. Optional.
  final String? barcode;

  /// Tingi: the product also comes in packs ("box" of [packSizeMilli]).
  /// Stock, sales and reports stay in the product's own unit.
  final String? packName;
  final int? packSizeMilli;

  /// Optional price of a whole pack (one piece then costs this / size).
  final int? packPriceCentavos;
  final ProductStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncFields sync;

  bool get isActive => status == ProductStatus.active && deletedAt == null;

  bool get hasPack => packName != null && packSizeMilli != null;

  /// Price of one piece when bought as part of a whole pack.
  int? get packUnitPriceCentavos {
    final price = packPriceCentavos, size = packSizeMilli;
    if (price == null || size == null) return null;
    return price * 1000 ~/ size;
  }

  StockState get stockState => evaluateStockState(
        stockMilli: stockQtyMilli,
        minStockMilli: minStockMilli,
      );

  /// Use [clearCategory] to remove the category (null means "unchanged").
  Product copyWith({
    String? categoryId,
    bool clearCategory = false,
    String? name,
    ProductUnit? unit,
    int? purchasePriceCentavos,
    int? sellingPriceCentavos,
    int? stockQtyMilli,
    int? minStockMilli,
    String? imagePath,
    bool clearImage = false,
    String? barcode,
    bool clearBarcode = false,
    String? packName,
    int? packSizeMilli,
    int? packPriceCentavos,
    bool clearPack = false,
    bool clearPackPrice = false,
    ProductStatus? status,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncFields? sync,
  }) =>
      Product(
        id: id,
        ownerId: ownerId,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        name: name ?? this.name,
        unit: unit ?? this.unit,
        purchasePriceCentavos:
            purchasePriceCentavos ?? this.purchasePriceCentavos,
        sellingPriceCentavos: sellingPriceCentavos ?? this.sellingPriceCentavos,
        stockQtyMilli: stockQtyMilli ?? this.stockQtyMilli,
        minStockMilli: minStockMilli ?? this.minStockMilli,
        imagePath: clearImage ? null : (imagePath ?? this.imagePath),
        barcode: clearBarcode ? null : (barcode ?? this.barcode),
        packName: clearPack ? null : (packName ?? this.packName),
        packSizeMilli: clearPack ? null : (packSizeMilli ?? this.packSizeMilli),
        packPriceCentavos: clearPack || clearPackPrice
            ? null
            : (packPriceCentavos ?? this.packPriceCentavos),
        status: status ?? this.status,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        sync: sync ?? this.sync,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'owner_id': ownerId,
        'category_id': categoryId,
        'name': name,
        'unit': unit.code,
        'purchase_price_centavos': purchasePriceCentavos,
        'selling_price_centavos': sellingPriceCentavos,
        'stock_qty_milli': stockQtyMilli,
        'min_stock_milli': minStockMilli,
        'image_path': imagePath,
        'barcode': barcode,
        'pack_name': packName,
        'pack_size_milli': packSizeMilli,
        'pack_price_centavos': packPriceCentavos,
        'status': status.code,
        'created_at': DbValues.ms(createdAt),
        'updated_at': DbValues.ms(updatedAt),
        'deleted_at': DbValues.msOrNull(deletedAt),
        ...sync.toRow(),
      };

  static Product fromRow(Map<String, Object?> row) => Product(
        id: row['id']! as String,
        ownerId: row['owner_id']! as String,
        categoryId: row['category_id'] as String?,
        name: row['name']! as String,
        unit: ProductUnit.fromCode(row['unit']! as String),
        purchasePriceCentavos: row['purchase_price_centavos']! as int,
        sellingPriceCentavos: row['selling_price_centavos']! as int,
        stockQtyMilli: row['stock_qty_milli']! as int,
        minStockMilli: row['min_stock_milli']! as int,
        imagePath: row['image_path'] as String?,
        barcode: row['barcode'] as String?,
        packName: row['pack_name'] as String?,
        packSizeMilli: row['pack_size_milli'] as int?,
        packPriceCentavos: row['pack_price_centavos'] as int?,
        status: ProductStatus.fromCode(row['status']! as String),
        createdAt: DbValues.date(row['created_at']),
        updatedAt: DbValues.date(row['updated_at']),
        deletedAt: DbValues.dateOrNull(row['deleted_at']),
        sync: SyncFields.fromRow(row),
      );
}
