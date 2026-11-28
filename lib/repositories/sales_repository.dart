import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/daos/product_dao.dart';
import '../core/database/daos/sale_dao.dart';
import '../core/database/daos/stock_movement_dao.dart';
import '../core/utils/money.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/quantity.dart';
import '../core/utils/result.dart';
import '../models/enums.dart';
import '../models/sale.dart';
import '../models/stock_movement.dart';
import 'repository_support.dart';
import 'transaction_numbers.dart';

/// One product line in a sale being recorded.
class SaleLineDraft {
  const SaleLineDraft({
    required this.productId,
    required this.quantityMilli,
    required this.unitPriceCentavos,
  });

  final String productId;
  final int quantityMilli;
  final int unitPriceCentavos;
}

/// A sale about to be saved. [id] is created when the sale screen opens, so
/// saving twice (double tap, retry) can never record two sales.
class SaleDraft {
  const SaleDraft({
    required this.id,
    required this.lines,
    this.amountReceivedCentavos,
    this.source = SaleSource.saleForm,
    this.paymentMethod = PaymentMethod.cash,
    this.customerId,
    this.staffId,
    this.transactionAt,
  });

  final String id;
  final List<SaleLineDraft> lines;

  /// Set only when a sale replaces an older one (returns), so it keeps the
  /// original date in reports. Normally the sale happens now.
  final DateTime? transactionAt;
  final int? amountReceivedCentavos;
  final SaleSource source;

  /// Utang needs [customerId]; no cash is received.
  final PaymentMethod paymentMethod;
  final String? customerId;

  /// Who recorded it: a staff member's id, or null for the owner.
  final String? staffId;
}

/// Why a sale was refused (the `detail` of an Err).
abstract final class SaleRule {
  static const String noLines = 'no_lines';
  static const String duplicateLine = 'duplicate_line';
  static const String quantity = 'quantity';
  static const String price = 'price';
  static const String cashTooLow = 'cash_too_low';

  /// Utang without a customer, or with a removed one.
  static const String customer = 'customer';
  static const String reason = 'reason';
  static const String alreadyReversed = 'already_reversed';

  /// A return quantity is missing, too big, or a fraction of a piece.
  static const String returnQuantity = 'return_quantity';
}

/// Why a sale is being reversed (Reverse sale sheet).
enum ReverseReason {
  wrongEntry('Wrong entry'),
  customerReturned('Customer returned items'),
  other('Other');

  const ReverseReason(this.label);
  final String label;
}

/// Sales in a date range, plus totals of the completed ones.
class SalesPeriod {
  const SalesPeriod({
    required this.sales,
    required this.totalCentavos,
    required this.count,
  });

  /// Newest first, including reversed sales (shown with a tag).
  final List<Sale> sales;

  /// Completed sales only.
  final int totalCentavos;
  final int count;
}

/// Records, lists and reverses sales.
///
/// Every sale is one SQLite transaction: the sale, its lines, each product's
/// new stock and each SALE movement are saved together or not at all.
class SalesRepository {
  SalesRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
    String Function()? newId,
    this.deviceCode,
  })  : _now = now ?? DateTime.now,
        _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;

  /// This phone's code in receipt numbers (`YYMMDD-K7-001`).
  final String? deviceCode;
  final LocalChangeBus changes;
  final DateTime Function() _now;
  final String Function() _newId;

  static const _products = ProductDao();
  static const _sales = SaleDao();
  static const _movements = StockMovementDao();

  String newSaleId() => _newId();

  Future<Sale?> find(String id) => _sales.findById(database.db, id);

  Future<List<SaleItem>> items(String saleId) =>
      _sales.itemsFor(database.db, saleId);

  /// Sales with [start] <= time < [end].
  Future<SalesPeriod> period(DateTime start, DateTime end) async {
    final sales = await _sales.between(
      database.db,
      ownerId,
      start.millisecondsSinceEpoch,
      end.millisecondsSinceEpoch,
    );
    final completed = sales.where((s) => !s.isReversed);
    return SalesPeriod(
      sales: sales,
      totalCentavos: completed.fold(0, (sum, s) => sum + s.totalCentavos),
      count: completed.length,
    );
  }

  /// Undoes a sale: every item goes back to stock (SALE_REVERSAL
  /// movements) and the sale is kept, marked reversed. One transaction.
  ///
  /// Archived products still get their stock back. Reversing twice is
  /// refused, so stock is never returned twice.
  Future<Result<Sale>> reverseSale(
    String saleId,
    ReverseReason reason, {
    String? note,
    String? byStaff,
  }) =>
      guardDb(() async {
        final cleanNote =
            note == null || cleanName(note).isEmpty ? null : cleanName(note);
        if (reason == ReverseReason.other && cleanNote == null) {
          return const Err(AppFailure.invalidInput, SaleRule.reason);
        }
        final reasonText = _byStaff(
          cleanNote == null ? reason.label : '${reason.label}: $cleanNote',
          byStaff,
        );
        if (reasonText.length > AppConstants.noteMax) {
          return const Err(AppFailure.invalidInput, SaleRule.reason);
        }

        final result = await database.transaction((txn) async {
          final sale = await _sales.findById(txn, saleId);
          if (sale == null || sale.ownerId != ownerId) {
            return const Err<Sale>(AppFailure.notFound);
          }
          if (sale.isReversed) {
            return const Err<Sale>(
                AppFailure.invalidInput, SaleRule.alreadyReversed);
          }
          final now = _now();
          final problem = await _checkReturnable(txn, saleId);
          if (problem != null) return Err<Sale>(problem.$1, problem.$2);
          await _returnAllToStock(txn, sale, reasonText, now);
          final reversed = sale.reversed(at: now, reason: reasonText);
          await _sales.update(txn, reversed);
          return Ok(reversed);
        });
        if (result.isOk) {
          changes.emit({
            AppTable.customers,
            AppTable.sales,
            AppTable.products,
            AppTable.stockMovements,
          });
        }
        return result;
      });

  /// Null when every item of the sale can go back to stock.
  Future<(AppFailure, String?)?> _checkReturnable(
    Transaction txn,
    String saleId,
  ) async {
    for (final item in await _sales.itemsFor(txn, saleId)) {
      final product = await _products.findById(txn, item.productId);
      if (product == null) return (AppFailure.notFound, null);
      if (product.stockQtyMilli + item.quantityMilli >
          AppConstants.maxQuantityMilli) {
        return (AppFailure.invalidInput, SaleRule.quantity);
      }
    }
    return null;
  }

  /// Puts every item of [sale] back in stock (SALE_REVERSAL movements).
  Future<void> _returnAllToStock(
    Transaction txn,
    Sale sale,
    String reasonText,
    DateTime now,
  ) async {
    for (final item in await _sales.itemsFor(txn, sale.id)) {
      final product = (await _products.findById(txn, item.productId))!;
      final after = product.stockQtyMilli + item.quantityMilli;
      await _products.update(
        txn,
        product.copyWith(
          stockQtyMilli: after,
          updatedAt: now,
          sync: product.sync.edited(),
        ),
      );
      await _movements.insert(
        txn,
        StockMovement(
          id: _newId(),
          ownerId: ownerId,
          productId: product.id,
          type: MovementType.saleReversal,
          quantityChangeMilli: item.quantityMilli,
          previousQtyMilli: product.stockQtyMilli,
          newQtyMilli: after,
          saleId: sale.id,
          reason: reasonText,
          createdAt: now,
        ),
      );
    }
  }

  static const String returnReason = 'Customer returned some items';

  /// Staff returns say who did them, e.g. "... (by Ana)".
  static String _byStaff(String reason, String? name) =>
      name == null ? reason : '$reason (by $name)';

  /// The customer brought back part of a sale. [returnedMilli] maps sale
  /// item id to how much came back.
  ///
  /// A saved sale can't be changed (the cloud only accepts completed ->
  /// reversed), so in ONE transaction: the sale is reversed (all its stock
  /// comes back), then a new sale is recorded for what the customer kept,
  /// at the same prices, date, payment and utang customer. Returns that
  /// new sale, or null when everything came back.
  Future<Result<Sale?>> returnItems(
    String saleId,
    Map<String, int> returnedMilli, {
    String? byStaff,
  }) => guardDb(() async {
    final why = _byStaff(returnReason, byStaff);
    try {
      final result = await database.transaction((txn) async {
        final sale = await _sales.findById(txn, saleId);
        if (sale == null || sale.ownerId != ownerId) {
          return const Err<Sale?>(AppFailure.notFound);
        }
        if (sale.isReversed) {
          return const Err<Sale?>(
            AppFailure.invalidInput,
            SaleRule.alreadyReversed,
          );
        }
        final items = await _sales.itemsFor(txn, saleId);
        final kept = <SaleLineDraft>[];
        var anyReturned = false;
        for (final item in items) {
          final back = returnedMilli[item.id] ?? 0;
          if (back < 0 ||
              back > item.quantityMilli ||
              (!item.unitSnapshot.allowsDecimal && !Quantity.isWhole(back))) {
            return const Err<Sale?>(
              AppFailure.invalidInput,
              SaleRule.returnQuantity,
            );
          }
          if (back > 0) anyReturned = true;
          if (item.quantityMilli - back > 0) {
            kept.add(
              SaleLineDraft(
                productId: item.productId,
                quantityMilli: item.quantityMilli - back,
                unitPriceCentavos: item.unitPriceCentavos,
              ),
            );
          }
        }
        if (!anyReturned) {
          return const Err<Sale?>(
            AppFailure.invalidInput,
            SaleRule.returnQuantity,
          );
        }
        final problem = await _checkReturnable(txn, saleId);
        if (problem != null) return Err<Sale?>(problem.$1, problem.$2);

        final now = _now();
        await _returnAllToStock(txn, sale, why, now);
        Sale? replacement;
        if (kept.isNotEmpty) {
          final r = await createSaleInTransaction(
            txn,
            SaleDraft(
              id: _newId(),
              lines: kept,
              source: sale.source,
              paymentMethod: sale.paymentMethod,
              customerId: sale.customerId,
              staffId: sale.staffId,
              transactionAt: sale.transactionAt,
            ),
          );
          // Undo the stock already returned above.
          if (r case Err(:final failure, :final detail)) {
            throw _Rollback(failure, detail);
          }
          replacement = (r as Ok<Sale>).value;
        }
        final reason = replacement == null
            ? why
            : '$why. New receipt ${replacement.transactionNo}';
        await _sales.update(txn, sale.reversed(at: now, reason: reason));
        return Ok<Sale?>(replacement);
      });
      if (result.isOk) {
        changes.emit({
          AppTable.customers,
          AppTable.sales,
          AppTable.products,
          AppTable.stockMovements,
        });
      }
      return result;
    } on _Rollback catch (e) {
      return Err<Sale?>(e.failure, e.detail);
    }
  });

  Future<Result<Sale>> createSale(SaleDraft draft) => guardDb(() async {
        final result = await database.transaction(
          (txn) => createSaleInTransaction(txn, draft),
        );
        if (result.isOk) {
          changes.emit({
            AppTable.customers,
            AppTable.sales,
            AppTable.saleItems,
            AppTable.products,
            AppTable.stockMovements,
          });
        }
        return result;
      });

  /// The sale steps, for callers that already hold a transaction.
  /// Returns Err without writing anything when a rule is broken; the caller's
  /// transaction must then not commit other changes either.
  Future<Result<Sale>> createSaleInTransaction(
    Transaction txn,
    SaleDraft draft,
  ) async {
    // Same id saved before (double tap or retry): return the saved sale.
    final existing = await _sales.findById(txn, draft.id);
    if (existing != null) return Ok(existing);

    if (draft.lines.isEmpty) {
      return const Err(AppFailure.invalidInput, SaleRule.noLines);
    }
    final ids = draft.lines.map((l) => l.productId).toSet();
    if (ids.length != draft.lines.length) {
      return const Err(AppFailure.invalidInput, SaleRule.duplicateLine);
    }

    final now = _now();
    final items = <SaleItem>[];
    final stockUpdates = <(String, int, int)>[]; // id, before, after
    var total = 0;

    for (final line in draft.lines) {
      final product = await _products.findById(txn, line.productId);
      if (product == null || !product.isActive) {
        return const Err(AppFailure.notFound);
      }
      if (line.quantityMilli <= 0 ||
          (!product.unit.allowsDecimal && !Quantity.isWhole(line.quantityMilli))) {
        return Err(AppFailure.invalidInput, SaleRule.quantity);
      }
      if (line.unitPriceCentavos < 0 ||
          line.unitPriceCentavos > AppConstants.maxPriceCentavos) {
        return const Err(AppFailure.invalidInput, SaleRule.price);
      }
      if (line.quantityMilli > product.stockQtyMilli) {
        return Err(AppFailure.insufficientStock, product.name);
      }
      final subtotal = Money.lineTotal(line.unitPriceCentavos, line.quantityMilli);
      total += subtotal;
      items.add(SaleItem(
        id: _newId(),
        saleId: draft.id,
        ownerId: ownerId,
        productId: product.id,
        productNameSnapshot: product.name,
        unitSnapshot: product.unit,
        quantityMilli: line.quantityMilli,
        unitPriceCentavos: line.unitPriceCentavos,
        unitCostCentavos: product.purchasePriceCentavos,
        subtotalCentavos: subtotal,
        createdAt: now,
      ));
      stockUpdates.add((
        product.id,
        product.stockQtyMilli,
        product.stockQtyMilli - line.quantityMilli,
      ));
    }

    // Utang needs a customer; a cash sale may name one too (Phase 23).
    final utang = draft.paymentMethod == PaymentMethod.utang;
    if (utang || draft.customerId != null) {
      final rows = draft.customerId == null
          ? const <Map<String, Object?>>[]
          : await txn.query(
              'customers',
              where: 'id = ? AND deleted_at IS NULL',
              whereArgs: [draft.customerId],
            );
      if (rows.isEmpty) {
        return const Err(AppFailure.invalidInput, SaleRule.customer);
      }
    }
    final received = utang ? null : draft.amountReceivedCentavos;
    if (received != null && received < total) {
      return const Err(AppFailure.invalidInput, SaleRule.cashTooLow);
    }

    final sale = Sale(
      id: draft.id,
      ownerId: ownerId,
      transactionNo: await _nextTransactionNo(txn, draft.transactionAt ?? now),
      transactionAt: draft.transactionAt ?? now,
      totalCentavos: total,
      amountReceivedCentavos: received,
      changeCentavos: received == null ? null : received - total,
      itemCount: items.length,
      source: draft.source,
      paymentMethod: draft.paymentMethod,
      customerId: draft.customerId,
      staffId: draft.staffId,
      createdAt: now,
      updatedAt: now,
    );

    await _sales.insert(txn, sale);
    for (final item in items) {
      await _sales.insertItem(txn, item);
    }
    for (final (productId, before, after) in stockUpdates) {
      final product = (await _products.findById(txn, productId))!;
      await _products.update(
        txn,
        product.copyWith(
          stockQtyMilli: after,
          updatedAt: now,
          sync: product.sync.edited(),
        ),
      );
      await _movements.insert(
        txn,
        StockMovement(
          id: _newId(),
          ownerId: ownerId,
          productId: productId,
          type: MovementType.sale,
          quantityChangeMilli: after - before,
          previousQtyMilli: before,
          newQtyMilli: after,
          saleId: sale.id,
          createdAt: now,
        ),
      );
    }
    return Ok(sale);
  }

  /// Next number for the sale's local day on this phone (see
  /// [TransactionNumbers]). Read from saved sales, so it stays right after
  /// a restore.
  Future<String> _nextTransactionNo(Transaction txn, DateTime now) =>
      TransactionNumbers.next(
        txn,
        ownerId: ownerId,
        at: now,
        deviceCode: deviceCode,
      );
}

/// Thrown inside a transaction to undo everything written in it.
class _Rollback implements Exception {
  const _Rollback(this.failure, this.detail);
  final AppFailure failure;
  final String? detail;
}
