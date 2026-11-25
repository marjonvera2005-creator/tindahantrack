import '../../models/enums.dart';

/// The single rule for stock status (docs/PHASE-1-PLAN.md section 6.1).
///
/// - 0 left                     -> out
/// - above 0 and at/below min   -> low
/// - above min                  -> available
///
/// With a minimum of 0 a product goes straight from available to out.
StockState evaluateStockState({
  required int stockMilli,
  required int minStockMilli,
}) {
  if (stockMilli < 0 || minStockMilli < 0) {
    throw ArgumentError('Stock and minimum stock can never be negative.');
  }
  if (stockMilli == 0) return StockState.out;
  if (stockMilli <= minStockMilli) return StockState.low;
  return StockState.available;
}
