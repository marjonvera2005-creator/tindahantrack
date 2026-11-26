import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/product_query.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';

import '../helpers/db.dart';

void main() {
  group('SalesStreak.fromDays', () {
    const today = 20000;

    test('counts back from today', () {
      final s = SalesStreak.fromDays({today, today - 1, today - 2}, today);
      expect(s.current, 3);
      expect(s.soldToday, isTrue);
      expect(s.lastSevenDays, [false, false, false, false, true, true, true]);
    });

    test('still alive today if yesterday had a sale', () {
      final s = SalesStreak.fromDays({today - 1, today - 2}, today);
      expect(s.current, 2);
      expect(s.soldToday, isFalse);
    });

    test('broken by a missed day; best remembers the longest run', () {
      final s = SalesStreak.fromDays(
        {today, today - 2, today - 3, today - 10, today - 11, today - 12,
          today - 13},
        today,
      );
      expect(s.current, 1);
      expect(s.best, 4);
    });

    test('nothing sold', () {
      final s = SalesStreak.fromDays({}, today);
      expect(s.current, 0);
      expect(s.best, 0);
    });
  });

  test('Home streak uses completed sales on local days', () async {
    // Thursday Nov 26, 2026, 9 AM on the phone.
    var clock = DateTime(2026, 11, 26, 9);
    final s = await openTestSession(now: () => clock);
    await s.settings.createStore('Tindahan ni Aling Nena');
    final coke = (await s.products.create(const ProductDraft(
      name: 'Coke Mismo 290ml',
      unit: ProductUnit.bottle,
      sellingPriceCentavos: 2000,
      openingStockMilli: 100000,
    )) as Ok<Product>)
        .value;
    Future<Sale> sellAt(DateTime at) async {
      clock = at;
      return (await s.sales.createSale(SaleDraft(
        id: s.sales.newSaleId(),
        lines: [
          SaleLineDraft(
              productId: coke.id, quantityMilli: 1000, unitPriceCentavos: 2000),
        ],
      )) as Ok<Sale>)
          .value;
    }

    await sellAt(DateTime(2026, 11, 23, 23, 50)); // Monday, late night
    await sellAt(DateTime(2026, 11, 24, 0, 10)); // Tuesday, just after midnight
    await sellAt(DateTime(2026, 11, 25, 8));
    final mistake = await sellAt(DateTime(2026, 11, 26, 8)); // today...
    await s.sales.reverseSale(mistake.id, ReverseReason.wrongEntry);

    clock = DateTime(2026, 11, 26, 9);
    var streak = (await s.dashboard.load()).streak;
    expect(streak.current, 3); // Mon, Tue, Wed; today's sale was reversed
    expect(streak.soldToday, isFalse);

    await sellAt(DateTime(2026, 11, 26, 10));
    streak = (await s.dashboard.load()).streak;
    expect(streak.current, 4);
    expect(streak.soldToday, isTrue);
    expect(streak.best, 4);
    await s.close();
  });
}
