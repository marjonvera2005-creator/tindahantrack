import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/daos/category_dao.dart';
import '../core/database/daos/product_dao.dart';
import '../core/database/daos/stock_movement_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/quantity.dart';
import '../core/utils/result.dart';
import '../models/enums.dart';
import '../models/product.dart';
import '../models/product_query.dart';
import '../models/stock_movement.dart';
import 'repository_support.dart';

/// Values for creating or editing a product. Money in centavos, quantities
/// in milli-units. [openingStockMilli] is used only when creating.
class ProductDraft {
  const ProductDraft({
    required this.name,
    this.categoryId,
    required this.unit,
    this.purchasePriceCentavos = 0,
    required this.sellingPriceCentavos,
    this.openingStockMilli = 0,
    this.minStockMilli = 0,
    this.imagePath,
    this.barcode,
    this.packName,
    this.packSizeMilli,
    this.packPriceCentavos,
  });

  /// Everything as it is now (to change one thing, e.g. the barcode).
  factory ProductDraft.keep(
    Product p, {
    String? barcode,
    String? categoryId,
  }) => ProductDraft(
    name: p.name,
    categoryId: categoryId ?? p.categoryId,
    unit: p.unit,
    purchasePriceCentavos: p.purchasePriceCentavos,
    sellingPriceCentavos: p.sellingPriceCentavos,
    minStockMilli: p.minStockMilli,
    imagePath: p.imagePath,
    barcode: barcode ?? p.barcode,
    packName: p.packName,
    packSizeMilli: p.packSizeMilli,
    packPriceCentavos: p.packPriceCentavos,
  );

  final String name;
  final String? categoryId;
  final ProductUnit unit;
  final int purchasePriceCentavos;
  final int sellingPriceCentavos;
  final int openingStockMilli;
  final int minStockMilli;
  final String? imagePath;
  final String? barcode;

  /// Tingi pack (all null = no pack). See [Product.packName].
  final String? packName;
  final int? packSizeMilli;
  final int? packPriceCentavos;
}

/// Why a product draft was refused (the `detail` of an invalidInput Err).
abstract final class ProductRule {
  static const String name = 'name';
  static const String sellingPrice = 'selling_price';
  static const String purchasePrice = 'purchase_price';
  static const String quantity = 'quantity';
  static const String category = 'category';
  static const String barcode = 'barcode';

  /// Another product (active or archived) already has this barcode.
  static const String barcodeInUse = 'barcode_in_use';

  /// Pack name missing/too long, or size not more than 1 whole unit.
  static const String pack = 'pack';

  /// The pack price does not split into an exact price per piece.
  static const String packPrice = 'pack_price';

  /// The unit cannot become a whole-number unit while stock has a fraction.
  static const String unitHasFraction = 'unit_has_fraction';
}

/// Products: create, edit, archive, restore, list and search.
///
/// Stock is never edited here after creation. Opening stock is recorded as
/// an ADJUSTMENT movement ("Opening stock") in the same transaction.
class ProductRepository {
  ProductRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
    String Function()? newId,
    this.dao = const ProductDao(),
    this.categoryDao = const CategoryDao(),
    this.movementDao = const StockMovementDao(),
  })  : _now = now ?? DateTime.now,
        _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final ProductDao dao;
  final CategoryDao categoryDao;
  final StockMovementDao movementDao;
  final DateTime Function() _now;
  final String Function() _newId;

  static const String openingStockReason = 'Opening stock';

  Future<List<ProductListItem>> list(ProductQuery query) =>
      dao.list(database.db, ownerId, query);

  Future<ProductListItem?> find(String id) => dao.findItem(database.db, id);

  /// The product with this scanned barcode (active or archived), or null.
  Future<Product?> findByBarcode(String code) {
    final clean = cleanBarcode(code);
    if (clean == null) return Future.value();
    return dao.findByBarcode(database.db, ownerId, clean);
  }

  /// Edit prices: new selling price and cost per product id. Everything
  /// is checked first, then saved in one transaction. Returns how many
  /// products changed; the detail of an Err is the product's name.
  Future<Result<int>> updatePrices(
    Map<String, ({int price, int cost})> prices,
  ) => guardDb(() async {
        final result = await database.transaction((txn) async {
          final changed = <Product>[];
          for (final MapEntry(key: id, value: v) in prices.entries) {
            final p = await dao.findById(txn, id);
            if (p == null || p.deletedAt != null) continue;
            if (v.price < 1 ||
                v.price > AppConstants.maxPriceCentavos ||
                v.cost < 0 ||
                v.cost > AppConstants.maxPriceCentavos) {
              return Err<int>(AppFailure.invalidInput, p.name);
            }
            if (v.price == p.sellingPriceCentavos &&
                v.cost == p.purchasePriceCentavos) {
              continue;
            }
            changed.add(p);
          }
          final now = _now();
          for (final p in changed) {
            final v = prices[p.id]!;
            await dao.update(
              txn,
              p.copyWith(
                sellingPriceCentavos: v.price,
                purchasePriceCentavos: v.cost,
                updatedAt: now,
                sync: p.sync.edited(),
              ),
            );
          }
          return Ok(changed.length);
        });
        if (result case Ok(:final value) when value > 0) {
          changes.emit({AppTable.products});
        }
        return result;
      });

  /// Puts a scanned barcode on a product (Link barcodes), keeping
  /// everything else as it is.
  Future<Result<Product>> setBarcode(String id, String code) async {
    final current = await dao.findById(database.db, id);
    if (current == null || current.deletedAt != null) {
      return const Err(AppFailure.notFound);
    }
    return update(id, ProductDraft.keep(current, barcode: code));
  }

  /// Trimmed barcode, or null when empty.
  static String? cleanBarcode(String? code) {
    final c = code?.trim();
    return c == null || c.isEmpty ? null : c;
  }

  /// 1 to 64 visible characters, no spaces or control characters.
  static bool isValidBarcode(String code) =>
      code.isNotEmpty &&
      code.length <= 64 &&
      code.codeUnits.every((u) => u > 0x20 && u != 0x7F);

  Future<List<StockMovement>> movements(
    String productId, {
    int limit = 20,
    int offset = 0,
  }) =>
      movementDao.forProduct(database.db, productId,
          limit: limit, offset: offset);

  /// For the "another product has this name" warning (not an error).
  Future<bool> nameInUse(String name, {String? excludeId}) =>
      dao.activeNameExists(database.db, ownerId, cleanName(name),
          excludeId: excludeId);

  Future<Result<Product>> create(ProductDraft draft) => guardDb(() async {
        final problem = await _check(draft, creating: true, id: null);
        if (problem != null) return Err(AppFailure.invalidInput, problem);

        final now = _now();
        final product = Product(
          id: _newId(),
          ownerId: ownerId,
          categoryId: draft.categoryId,
          name: cleanName(draft.name),
          unit: draft.unit,
          purchasePriceCentavos: draft.purchasePriceCentavos,
          sellingPriceCentavos: draft.sellingPriceCentavos,
          stockQtyMilli: draft.openingStockMilli,
          minStockMilli: draft.minStockMilli,
          imagePath: draft.imagePath,
          barcode: cleanBarcode(draft.barcode),
          packName: draft.packName?.trim(),
          packSizeMilli: draft.packSizeMilli,
          packPriceCentavos: draft.packPriceCentavos,
          createdAt: now,
          updatedAt: now,
        );

        await database.transaction((txn) async {
          await dao.insert(txn, product);
          if (draft.openingStockMilli > 0) {
            await movementDao.insert(
              txn,
              StockMovement(
                id: _newId(),
                ownerId: ownerId,
                productId: product.id,
                type: MovementType.adjustment,
                quantityChangeMilli: draft.openingStockMilli,
                previousQtyMilli: 0,
                newQtyMilli: draft.openingStockMilli,
                unitCostCentavos: draft.purchasePriceCentavos,
                reason: openingStockReason,
                createdAt: now,
              ),
            );
          }
        });
        changes.emit({AppTable.products, AppTable.stockMovements});
        return Ok(product);
      });

  /// Edits details. Stock quantity is not changed here.
  Future<Result<Product>> update(String id, ProductDraft draft) =>
      guardDb(() async {
        final current = await dao.findById(database.db, id);
        if (current == null || current.deletedAt != null) {
          return const Err(AppFailure.notFound);
        }
        final problem = await _check(draft, creating: false, id: id);
        if (problem != null) return Err(AppFailure.invalidInput, problem);
        if (!draft.unit.allowsDecimal &&
            !Quantity.isWhole(current.stockQtyMilli)) {
          return const Err(AppFailure.invalidInput, ProductRule.unitHasFraction);
        }

        final updated = current.copyWith(
          name: cleanName(draft.name),
          categoryId: draft.categoryId,
          clearCategory: draft.categoryId == null,
          unit: draft.unit,
          purchasePriceCentavos: draft.purchasePriceCentavos,
          sellingPriceCentavos: draft.sellingPriceCentavos,
          minStockMilli: draft.minStockMilli,
          imagePath: draft.imagePath,
          clearImage: draft.imagePath == null,
          barcode: cleanBarcode(draft.barcode),
          clearBarcode: cleanBarcode(draft.barcode) == null,
          packName: draft.packName?.trim(),
          packSizeMilli: draft.packSizeMilli,
          packPriceCentavos: draft.packPriceCentavos,
          clearPack: draft.packName == null,
          clearPackPrice: draft.packPriceCentavos == null,
          updatedAt: _now(),
          sync: current.sync.edited(),
        );
        await dao.update(database.db, updated);
        changes.emit({AppTable.products});
        return Ok(updated);
      });

  /// Hides the product from lists, counts and alerts. History stays.
  Future<Result<Product>> archive(String id) =>
      _setStatus(id, ProductStatus.archived);

  Future<Result<Product>> restore(String id) =>
      _setStatus(id, ProductStatus.active);

  /// "Delete forever" from the Trash. Only products already in the Trash
  /// (archived). The row is kept but marked removed (deleted_at), because
  /// past sales and stock history point to it; it no longer shows anywhere
  /// and its barcode is free again. The removal is backed up like any edit.
  Future<Result<Product>> deleteForever(String id) => guardDb(() async {
        final current = await dao.findById(database.db, id);
        if (current == null || current.deletedAt != null) {
          return const Err(AppFailure.notFound);
        }
        if (current.status != ProductStatus.archived) {
          return const Err(AppFailure.invalidInput);
        }
        final now = _now();
        final updated = current.copyWith(
          deletedAt: now,
          updatedAt: now,
          sync: current.sync.edited(),
        );
        await dao.update(database.db, updated);
        changes.emit({AppTable.products});
        return Ok(updated);
      });

  /// Deletes every product in the Trash forever. Returns how many.
  Future<Result<int>> emptyTrash() => guardDb(() async {
        final trash = await dao.list(
          database.db,
          ownerId,
          const ProductQuery(status: ProductStatus.archived),
        );
        final now = _now();
        await database.transaction((txn) async {
          for (final item in trash) {
            final p = item.product;
            await dao.update(
              txn,
              p.copyWith(
                deletedAt: now,
                updatedAt: now,
                sync: p.sync.edited(),
              ),
            );
          }
        });
        if (trash.isNotEmpty) changes.emit({AppTable.products});
        return Ok(trash.length);
      });

  Future<Result<Product>> _setStatus(String id, ProductStatus status) =>
      guardDb(() async {
        final current = await dao.findById(database.db, id);
        if (current == null || current.deletedAt != null) {
          return const Err(AppFailure.notFound);
        }
        if (current.status == status) return Ok(current);
        final updated = current.copyWith(
          status: status,
          updatedAt: _now(),
          sync: current.sync.edited(),
        );
        await dao.update(database.db, updated);
        changes.emit({AppTable.products});
        return Ok(updated);
      });

  /// Returns the broken rule, or null when the draft is valid.
  Future<String?> _check(
    ProductDraft d, {
    required bool creating,
    required String? id,
  }) async {
    final name = cleanName(d.name);
    if (name.isEmpty || name.length > AppConstants.productNameMax) {
      return ProductRule.name;
    }
    if (d.sellingPriceCentavos < 1 ||
        d.sellingPriceCentavos > AppConstants.maxPriceCentavos) {
      return ProductRule.sellingPrice;
    }
    if (d.purchasePriceCentavos < 0 ||
        d.purchasePriceCentavos > AppConstants.maxPriceCentavos) {
      return ProductRule.purchasePrice;
    }
    for (final q in [if (creating) d.openingStockMilli, d.minStockMilli]) {
      if (q < 0 || q > AppConstants.maxQuantityMilli) {
        return ProductRule.quantity;
      }
      if (!d.unit.allowsDecimal && !Quantity.isWhole(q)) {
        return ProductRule.quantity;
      }
    }
    final categoryId = d.categoryId;
    if (categoryId != null) {
      final c = await categoryDao.findById(database.db, categoryId);
      if (c == null || c.isDeleted) return ProductRule.category;
    }
    final packName = d.packName?.trim();
    if (packName != null || d.packSizeMilli != null) {
      final size = d.packSizeMilli;
      if (packName == null ||
          packName.isEmpty ||
          packName.length > 20 ||
          size == null ||
          size <= AppConstants.milliPerUnit ||
          size > AppConstants.maxQuantityMilli ||
          (!d.unit.allowsDecimal && !Quantity.isWhole(size))) {
        return ProductRule.pack;
      }
      final price = d.packPriceCentavos;
      if (price != null &&
          (price < 1 ||
              price > AppConstants.maxPriceCentavos ||
              (price * 1000) % size != 0)) {
        return ProductRule.packPrice;
      }
    } else if (d.packPriceCentavos != null) {
      return ProductRule.pack;
    }
    final barcode = cleanBarcode(d.barcode);
    if (barcode != null) {
      if (!isValidBarcode(barcode)) return ProductRule.barcode;
      final owner = await dao.findByBarcode(database.db, ownerId, barcode);
      if (owner != null && owner.id != id) return ProductRule.barcodeInUse;
    }
    return null;
  }
}
