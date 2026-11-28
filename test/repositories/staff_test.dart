import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/storage/key_value_store.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/models/product.dart';
import 'package:tindahantrack/models/sale.dart';
import 'package:tindahantrack/models/staff.dart';
import 'package:tindahantrack/providers/app_lock_provider.dart';
import 'package:tindahantrack/repositories/product_repository.dart';
import 'package:tindahantrack/repositories/sales_repository.dart';
import 'package:tindahantrack/repositories/staff_repository.dart';
import 'package:tindahantrack/services/connectivity_service.dart';
import 'package:tindahantrack/services/pin_service.dart';
import 'package:tindahantrack/session/owner_session.dart';
import 'package:tindahantrack/sync/sync_service.dart';

import '../helpers/db.dart';
import '../helpers/fake_sync_api.dart';
import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final opened = <OwnerSession>[];
  tearDown(() async {
    for (final s in opened) {
      await s.close();
    }
    opened.clear();
  });

  Future<OwnerSession> open() async {
    final s = await openTestSession();
    opened.add(s);
    return s;
  }

  late PinService pins;
  setUp(() async {
    pins = fastPinService(InMemoryKeyValueStore());
    await pins.setPin('1234');
  });

  Future<Result<StaffMember>> add(OwnerSession s, String name, String pin) =>
      s.staff.add(
        name: name,
        pin: pin,
        pinLength: 4,
        isOwnerPin: pins.isOwnerPin,
      );

  Future<Product> coke(OwnerSession s) async =>
      (await s.products.create(const ProductDraft(
        name: 'Coke Mismo',
        unit: ProductUnit.bottle,
        sellingPriceCentavos: 2000,
        openingStockMilli: 50000,
      )) as Ok<Product>)
          .value;

  Future<Sale> sell(OwnerSession s, Product p, {String? staffId}) async =>
      (await s.sales.createSale(SaleDraft(
        id: s.sales.newSaleId(),
        staffId: staffId,
        lines: [
          SaleLineDraft(
            productId: p.id,
            quantityMilli: 1000,
            unitPriceCentavos: 2000,
          ),
        ],
      )) as Ok<Sale>)
          .value;

  test('add staff: the PIN is checked, stored only as a hash', () async {
    final s = await open();
    final ana = (await add(s, '  Ana  ', '5678') as Ok<StaffMember>).value;
    expect(ana.name, 'Ana');
    expect(ana.pinHash, isNot(contains('5678')));
    expect((await s.staff.matchPin('5678'))?.id, ana.id);
    expect(await s.staff.matchPin('5679'), isNull);

    Future<String?> refused(String name, String pin) async =>
        ((await add(s, name, pin)) as Err).detail;
    expect(await refused('', '1111'), StaffRule.name);
    expect(await refused('ana', '1111'), StaffRule.nameTaken);
    expect(await refused('Ben', '123'), StaffRule.pin);
    expect(await refused('Ben', '12a4'), StaffRule.pin);
    expect(await refused('Ben', '1234'), StaffRule.pinTaken); // owner's
    expect(await refused('Ben', '5678'), StaffRule.pinTaken); // Ana's
    expect((await add(s, 'Ben', '2468')).isOk, isTrue);
    expect((await s.staff.list()).map((m) => m.name), ['Ana', 'Ben']);
  });

  test('removed staff: the PIN stops working, old sales keep the name',
      () async {
    final s = await open();
    final ana = (await add(s, 'Ana', '5678') as Ok<StaffMember>).value;
    final sale = await sell(s, await coke(s), staffId: ana.id);
    expect((await s.staff.remove(ana.id)).isOk, isTrue);
    expect(await s.staff.matchPin('5678'), isNull);
    expect(await s.staff.list(), isEmpty);
    final saved = (await s.sales.find(sale.id))!;
    expect(saved.staffId, ana.id);
    expect((await s.staff.find(ana.id))!.name, 'Ana');
  });

  test('returns done by staff say who did them', () async {
    final s = await open();
    final p = await coke(s);
    final whole = await sell(s, p);
    final r = await s.sales.reverseSale(
      whole.id,
      ReverseReason.customerReturned,
      byStaff: 'Ana',
    );
    expect((r as Ok<Sale>).value.reversalReason,
        'Customer returned items (by Ana)');

    final two = (await s.sales.createSale(SaleDraft(
      id: s.sales.newSaleId(),
      lines: [
        SaleLineDraft(
          productId: p.id,
          quantityMilli: 2000,
          unitPriceCentavos: 2000,
        ),
      ],
    )) as Ok<Sale>)
        .value;
    final item = (await s.sales.items(two.id)).single;
    final kept = ((await s.sales.returnItems(
      two.id,
      {item.id: 1000},
      byStaff: 'Ana',
    )) as Ok<Sale?>)
        .value!;
    final old = (await s.sales.find(two.id))!;
    expect(old.reversalReason,
        'Customer returned some items (by Ana). New receipt ${kept.transactionNo}');
  });

  test("the owner's list shows what each staff sold today", () async {
    final s = await open();
    final ana = (await add(s, 'Ana', '5678') as Ok<StaffMember>).value;
    final p = await coke(s);
    await sell(s, p, staffId: ana.id);
    await sell(s, p, staffId: ana.id);
    await sell(s, p); // the owner's own sale
    final today = (await s.staff.listWithToday()).single;
    expect(today.salesToday, 2);
    expect(today.totalTodayCentavos, 4000);
  });

  test('PIN screen: owner PIN opens everything, staff PIN opens staff mode',
      () async {
    final s = await open();
    final ana = (await add(s, 'Ana', '5678') as Ok<StaffMember>).value;
    final lock = AppLockProvider(pins);
    await lock.init();
    expect(lock.locked, isTrue);

    expect(await lock.tryUnlock('5678', matchStaff: s.staff.matchPin),
        isA<PinOtherAccepted>());
    expect(lock.locked, isFalse);
    expect(lock.staff?.id, ana.id);

    lock.lockNow();
    expect(lock.locked, isTrue);
    expect(await lock.tryUnlock('0000', matchStaff: s.staff.matchPin),
        isA<PinWrong>());
    expect(lock.locked, isTrue);
    expect(await lock.tryUnlock('1234', matchStaff: s.staff.matchPin),
        isA<PinCorrect>());
    expect(lock.isStaff, isFalse);
    lock.dispose();
  });

  test('PINs are hashed in a background isolate, like on the phone',
      () async {
    // The phone hashes off the main thread. Only the PIN and hashes may be
    // sent to that isolate (a bug once sent the whole repository).
    final s = await open();
    final real = StaffRepository(
      database: s.database,
      ownerId: s.ownerId,
      changes: s.changes,
      iterations: 10,
    );
    final realPins = PinService(InMemoryKeyValueStore(), iterations: 10);
    await realPins.setPin('1234');
    final r = await real.add(
      name: 'Ana',
      pin: '5678',
      pinLength: 4,
      isOwnerPin: realPins.isOwnerPin,
    );
    expect(r.isOk, isTrue);
    expect((await real.matchPin('5678'))?.name, 'Ana');
    expect(await real.matchPin('1111'), isNull);
    expect(await realPins.isOwnerPin('1234'), isTrue);
  });

  group('sync', () {
    late FakeSyncApi cloud;
    final net = FixedConnectivity(online: true);
    setUp(() => cloud = FakeSyncApi());

    SyncService syncFor(OwnerSession s) => SyncService(
          database: s.database,
          ownerId: s.ownerId,
          changes: s.changes,
          connectivity: net,
          alerts: s.alerts,
          api: cloud,
          deviceCode: s.sales.deviceCode,
        );

    test("staff and who sold what reach the store's other phone", () async {
      final a = await open();
      await a.settings.createStore('Kerlyn');
      final ana = (await add(a, 'Ana', '5678') as Ok<StaffMember>).value;
      final sale = await sell(a, await coke(a), staffId: ana.id);
      expect(await syncFor(a).sync(), SyncOutcome.done);
      expect(cloud.table('staff'), hasLength(1));

      final b = await open();
      expect(await syncFor(b).restore(), RestoreOutcome.restored);
      expect((await b.staff.matchPin('5678'))?.name, 'Ana');
      expect((await b.sales.find(sale.id))!.staffId, ana.id);

      // Removed on phone A: the PIN stops working on phone B too.
      await a.staff.remove(ana.id);
      expect(await syncFor(a).sync(), SyncOutcome.done);
      expect(await syncFor(b).sync(), SyncOutcome.done);
      expect(await b.staff.matchPin('5678'), isNull);
    });

    test('a server without the staff update: the rest still syncs', () async {
      cloud.missingTables.add('staff');
      final a = await open();
      await a.settings.createStore('Kerlyn');
      await add(a, 'Ana', '5678');
      final sync = syncFor(a);
      expect(await sync.sync(), SyncOutcome.done);
      expect(sync.tablesNotSetUp, {'staff'});
      cloud.missingTables.clear();
      expect(await sync.sync(), SyncOutcome.done);
      expect(cloud.table('staff'), hasLength(1));
    });
  });
}
