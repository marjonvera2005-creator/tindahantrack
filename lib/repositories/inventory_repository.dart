import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/daos/product_dao.dart';
import '../core/database/daos/stock_movement_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/quantity.dart';
import '../core/utils/result.dart';
import '../models/enums.dart';
import '../models/product.dart';
import '../models/sale.dart';
import '../models/stock_movement.dart';
import 'repository_support.dart';
import 'sales_repository.dart';

/// Why stock is being reduced (Reduce stock sheet).
enum ReduceReason {
  /// Creates a real one-item sale so it shows in sales and reports.
  soldToCustomer('Sold to customer'),
  damagedOrExpired('Damaged or expired'),
  householdUse('Used by household'),
  countCorrection('Count correction');

  const ReduceReason(this.label);
  final String label;
}

/// Before and after a stock change, for the confirmation message.
class StockChange {
  const StockChange({
    required this.before,
    required this.after,
    this.sale,
  });

  final Product before;
  final Product after;

  /// Set when the change was a "Sold to customer" sale.
  final Sale? sale;
}

/// Why a stock change was refused (the `detail` of an invalidInput Err).
abstract final class StockRule {
  static const String quantity = 'quantity';
  static const String tooMuch = 'too_much';
  static const String cost = 'cost';
  static const String price = 'price';
  static const String note = 'note';
}

/// Add stock and reduce stock. Each change updates the product and writes a
/// stock movement in one transaction; stock can never go below zero.
class InventoryRepository {
  InventoryRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    required this.sales,
    DateTime Function()? now,
    String Function()? newId,
  })  : _now = now ?? DateTime.now,
        _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final SalesRepository sales;
  final DateTime Function() _now;
  final String Function() _newId;

  static const _products = ProductDao();
  static const _movements = StockMovementDao();

  /// Restock. [unitCostCentavos] is what was paid this time (defaults to the
  /// product's purchase cost). With [updatePurchaseCost] the product's cost
  /// is changed too, so future profit uses the new price.
  Future<Result<StockChange>> addStock(
    String productId,
    int quantityMilli, {
    int? unitCostCentavos,
    bool updatePurchaseCost = false,
    String? note,
  }) =>
      guardDb(() async {
        final cleanNote = _cleanNote(note);
        if (cleanNote != null && cleanNote.length > AppConstants.noteMax) {
          return const Err(AppFailure.invalidInput, StockRule.note);
        }
        if (unitCostCentavos != null &&
            (unitCostCentavos < 0 ||
                unitCostCentavos > AppConstants.maxPriceCentavos)) {
          return const Err(AppFailure.invalidInput, StockRule.cost);
        }

        final result = await database.transaction((txn) async {
          final p = await _products.findById(txn, productId);
          if (p == null || !p.isActive) {
            return const Err<StockChange>(AppFailure.notFound);
          }
          final qtyProblem = _checkQuantity(p, quantityMilli);
          if (qtyProblem != null) return qtyProblem;
          final after = p.stockQtyMilli + quantityMilli;
          if (after > AppConstants.maxQuantityMilli) {
            return const Err<StockChange>(
                AppFailure.invalidInput, StockRule.tooMuch);
          }

          final now = _now();
          final cost = unitCostCentavos ?? p.purchasePriceCentavos;
          final updated = p.copyWith(
            stockQtyMilli: after,
            purchasePriceCentavos:
                updatePurchaseCost && unitCostCentavos != null
                    ? unitCostCentavos
                    : null,
            updatedAt: now,
            sync: p.sync.edited(),
          );
          await _products.update(txn, updated);
          await _movements.insert(
            txn,
            StockMovement(
              id: _newId(),
              ownerId: ownerId,
              productId: p.id,
              type: MovementType.restock,
              quantityChangeMilli: quantityMilli,
              previousQtyMilli: p.stockQtyMilli,
              newQtyMilli: after,
              unitCostCentavos: cost,
              reason: cleanNote,
              createdAt: now,
            ),
          );
          return Ok(StockChange(before: p, after: updated));
        });
        if (result.isOk) {
          changes.emit({AppTable.products, AppTable.stockMovements});
        }
        return result;
      });

  static const String countReason = 'Stock count';

  /// Count stock: [counted] maps product id to what is on the shelf now.
  /// Each product that differs gets one ADJUSTMENT movement "Stock count"
  /// for the difference (up or down), all in one transaction. Returns how
  /// many products changed. A bad number refuses the whole save, with the
  /// product's name as the detail.
  Future<Result<int>> saveCounts(Map<String, int> counted) => guardDb(() async {
        final result = await database.transaction((txn) async {
          // Check every number first: returning Err does not undo writes
          // already made in this transaction.
          final products = <Product>[];
          for (final MapEntry(key: id, value: qty) in counted.entries) {
            final p = await _products.findById(txn, id);
            if (p == null || !p.isActive) continue;
            if (qty < 0 ||
                qty > AppConstants.maxQuantityMilli ||
                (!p.unit.allowsDecimal && !Quantity.isWhole(qty))) {
              return Err<int>(AppFailure.invalidInput, p.name);
            }
            products.add(p);
          }
          final now = _now();
          var changed = 0;
          for (final p in products) {
            final qty = counted[p.id]!;
            final diff = qty - p.stockQtyMilli;
            if (diff == 0) continue;
            final updated = p.copyWith(
              stockQtyMilli: qty,
              updatedAt: now,
              sync: p.sync.edited(),
            );
            await _products.update(txn, updated);
            await _movements.insert(
              txn,
              StockMovement(
                id: _newId(),
                ownerId: ownerId,
                productId: p.id,
                type: MovementType.adjustment,
                quantityChangeMilli: diff,
                previousQtyMilli: p.stockQtyMilli,
                newQtyMilli: qty,
                reason: countReason,
                createdAt: now,
              ),
            );
            changed++;
          }
          return Ok(changed);
        });
        if (result case Ok(:final value) when value > 0) {
          changes.emit({AppTable.products, AppTable.stockMovements});
        }
        return result;
      });

  /// Reduce stock. "Sold to customer" records a one-item sale at
  /// [unitPriceCentavos] (defaults to the selling price); other reasons
  /// record an ADJUSTMENT.
  Future<Result<StockChange>> reduceStock(
    String productId,
    int quantityMilli,
    ReduceReason reason, {
    int? unitPriceCentavos,
    String? note,
    String? saleId,
  }) =>
      guardDb(() async {
        final cleanNote = _cleanNote(note);
        final reasonText =
            cleanNote == null ? reason.label : '${reason.label}: $cleanNote';
        if (reasonText.length > AppConstants.noteMax) {
          return const Err(AppFailure.invalidInput, StockRule.note);
        }

        final result = await database.transaction((txn) async {
          final p = await _products.findById(txn, productId);
          if (p == null || !p.isActive) {
            return const Err<StockChange>(AppFailure.notFound);
          }
          final qtyProblem = _checkQuantity(p, quantityMilli);
          if (qtyProblem != null) return qtyProblem;
          if (quantityMilli > p.stockQtyMilli) {
            return Err<StockChange>(AppFailure.insufficientStock, p.name);
          }

          if (reason == ReduceReason.soldToCustomer) {
            final price = unitPriceCentavos ?? p.sellingPriceCentavos;
            final sale = await sales.createSaleInTransaction(
              txn,
              SaleDraft(
                id: saleId ?? _newId(),
                source: SaleSource.reduceStock,
                lines: [
                  SaleLineDraft(
                    productId: p.id,
                    quantityMilli: quantityMilli,
                    unitPriceCentavos: price,
                  ),
                ],
              ),
            );
            switch (sale) {
              case Err(:final failure, :final detail):
                return Err<StockChange>(failure,
                    detail == SaleRule.price ? StockRule.price : detail);
              case Ok(:final value):
                final after = (await _products.findById(txn, p.id))!;
                return Ok(StockChange(before: p, after: after, sale: value));
            }
          }

          final now = _now();
          final updated = p.copyWith(
            stockQtyMilli: p.stockQtyMilli - quantityMilli,
            updatedAt: now,
            sync: p.sync.edited(),
          );
          await _products.update(txn, updated);
          await _movements.insert(
            txn,
            StockMovement(
              id: _newId(),
              ownerId: ownerId,
              productId: p.id,
              type: MovementType.adjustment,
              quantityChangeMilli: -quantityMilli,
              previousQtyMilli: p.stockQtyMilli,
              newQtyMilli: updated.stockQtyMilli,
              reason: reasonText,
              createdAt: now,
            ),
          );
          return Ok(StockChange(before: p, after: updated));
        });

        if (result case Ok(:final value)) {
          changes.emit({
            AppTable.products,
            AppTable.stockMovements,
            if (value.sale != null) ...{AppTable.sales, AppTable.saleItems},
          });
        }
        return result;
      });

  static Err<StockChange>? _checkQuantity(Product p, int quantityMilli) {
    if (quantityMilli <= 0 || quantityMilli > AppConstants.maxQuantityMilli) {
      return const Err(AppFailure.invalidInput, StockRule.quantity);
    }
    if (!p.unit.allowsDecimal && !Quantity.isWhole(quantityMilli)) {
      return const Err(AppFailure.invalidInput, StockRule.quantity);
    }
    return null;
  }

  static String? _cleanNote(String? note) {
    if (note == null) return null;
    final clean = cleanName(note);
    return clean.isEmpty ? null : clean;
  }
}
