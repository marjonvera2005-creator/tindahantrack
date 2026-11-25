import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/stock_state.dart';
import 'package:tindahantrack/models/enums.dart';

void main() {
  StockState eval(int stock, int min) =>
      evaluateStockState(stockMilli: stock, minStockMilli: min);

  test('zero stock is out', () {
    expect(eval(0, 0), StockState.out);
    expect(eval(0, 5000), StockState.out);
  });

  test('above zero and at or below minimum is low', () {
    expect(eval(5000, 5000), StockState.low);
    expect(eval(1, 5000), StockState.low);
  });

  test('above minimum is available', () {
    expect(eval(5001, 5000), StockState.available);
    expect(eval(1000, 0), StockState.available);
  });

  test('minimum of 0 skips low', () {
    expect(eval(1, 0), StockState.available);
  });

  test('negative values are rejected', () {
    expect(() => eval(-1, 0), throwsArgumentError);
    expect(() => eval(0, -1), throwsArgumentError);
  });
}
