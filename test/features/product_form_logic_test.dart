import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/features/products/product_form_logic.dart';
import 'package:tindahantrack/models/enums.dart';

void main() {
  ProductFormCheck check({
    String name = 'Coke Mismo 290ml',
    ProductUnit? unit = ProductUnit.bottle,
    String selling = '20',
    String purchase = '',
    String opening = '',
    String min = '',
    bool creating = true,
  }) =>
      checkProductForm(
        ProductFormInput(
          name: name,
          unit: unit,
          sellingPrice: selling,
          purchasePrice: purchase,
          openingStock: opening,
          minStock: min,
        ),
        creating: creating,
      );

  test('minimal valid form: empty optional fields mean zero', () {
    final c = check();
    expect(c.isValid, isTrue);
    expect(c.draft!.sellingPriceCentavos, 2000);
    expect(c.draft!.purchasePriceCentavos, 0);
    expect(c.draft!.openingStockMilli, 0);
    expect(c.draft!.minStockMilli, 0);
  });

  test('parses money and quantities exactly', () {
    final c = check(
      unit: ProductUnit.kilogram,
      selling: '54.50',
      purchase: '48.25',
      opening: '12.5',
      min: '2.25',
    );
    expect(c.draft!.sellingPriceCentavos, 5450);
    expect(c.draft!.purchasePriceCentavos, 4825);
    expect(c.draft!.openingStockMilli, 12500);
    expect(c.draft!.minStockMilli, 2250);
  });

  test('reports each bad field', () {
    final c = check(
      name: ' ',
      selling: '0',
      purchase: '1.234',
      opening: '1.5',
    );
    expect(c.isValid, isFalse);
    expect(c.errors.keys,
        containsAll([ProductField.name, ProductField.sellingPrice,
            ProductField.purchasePrice, ProductField.openingStock]));
    expect(c.errors[ProductField.openingStock], 'Use whole numbers for bottles.');
  });

  test('a unit must be chosen', () {
    expect(check(unit: null).errors.keys, contains(ProductField.unit));
  });

  test('opening stock is ignored when editing', () {
    final c = check(opening: 'abc', creating: false);
    expect(c.isValid, isTrue);
    expect(c.draft!.openingStockMilli, 0);
  });

  test('selling below cost warns but still saves', () {
    final c = check(selling: '18', purchase: '19.50');
    expect(c.isValid, isTrue);
    expect(c.lossWarning, contains('₱1.50'));
    expect(check(selling: '20', purchase: '19.50').lossWarning, isNull);
  });
}
