import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/db_values.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/result.dart';
import '../models/customer.dart';
import 'repository_support.dart';

/// Why a customer change was refused (the `detail` of an Err).
abstract final class CustomerRule {
  static const String name = 'name';
  static const String phone = 'phone';
  static const String note = 'note';
  static const String limit = 'limit';
  static const String amount = 'amount';

  /// A payment bigger than what the customer owes.
  static const String moreThanBalance = 'more_than_balance';

  /// A customer who still owes cannot be removed.
  static const String stillOwes = 'still_owes';
}

/// Utang / listahan: customers, payments and balances. All on the phone,
/// backed up like everything else.
class CustomerRepository {
  CustomerRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
    String Function()? newId,
  }) : _now = now ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final DateTime Function() _now;
  final String Function() _newId;

  /// Balance = utang sales still completed - payments not voided.
  static const String _balance = '''
    COALESCE((SELECT SUM(s.total_centavos) FROM sales s
              WHERE s.customer_id = c.id AND s.payment_method = 'utang'
                AND s.status = 'completed'), 0)
    - COALESCE((SELECT SUM(p.amount_centavos) FROM customer_payments p
                WHERE p.customer_id = c.id AND p.voided_at IS NULL), 0)
  ''';

  /// Active customers, who owes most first, then by name.
  Future<List<CustomerWithBalance>> list({String search = ''}) async {
    final q = search.trim().toLowerCase();
    final rows = await database.db.rawQuery(
      '''
      SELECT c.*, ($_balance) AS balance FROM customers c
      WHERE c.owner_id = ? AND c.deleted_at IS NULL
        AND (? = '' OR lower(c.name) LIKE ? OR c.phone LIKE ?)
      ORDER BY balance DESC, c.name COLLATE NOCASE
      ''',
      [ownerId, q, '%$q%', '%$q%'],
    );
    return [
      for (final r in rows)
        CustomerWithBalance(Customer.fromRow(r), r['balance']! as int),
    ];
  }

  Future<CustomerWithBalance?> find(String id) async {
    final rows = await database.db.rawQuery(
      'SELECT c.*, ($_balance) AS balance FROM customers c WHERE c.id = ?',
      [id],
    );
    if (rows.isEmpty) return null;
    return CustomerWithBalance(
      Customer.fromRow(rows.first),
      rows.first['balance']! as int,
    );
  }

  Future<int> balanceOf(String id) async =>
      (await find(id))?.balanceCentavos ?? 0;

  /// Utang sales and payments, newest first.
  Future<List<UtangEntry>> history(String customerId) async {
    final db = database.db;
    final sales = await db.query(
      'sales',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    final payments = await db.query(
      'customer_payments',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    final out = <UtangEntry>[
      for (final s in sales)
        UtangEntry.sale(
          at: DbValues.date(s['transaction_at']),
          amountCentavos: s['total_centavos']! as int,
          saleId: s['id']! as String,
          transactionNo: s['transaction_no']! as String,
          cancelled: s['status'] == 'reversed',
          paidCash: s['payment_method'] != 'utang',
        ),
      for (final p in payments)
        UtangEntry.payment(CustomerPayment.fromRow(p)),
    ];
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  /// Total owed by everyone, how many owe, and payments received today.
  Future<UtangSummary> summary() => summaryOf(database.db, ownerId, _now());

  static Future<UtangSummary> summaryOf(
    DatabaseExecutor db,
    String ownerId,
    DateTime now,
  ) async {
    final owing = await db.rawQuery(
      '''
      SELECT COUNT(*) AS n, COALESCE(SUM(balance), 0) AS total FROM (
        SELECT ($_balance) AS balance FROM customers c
        WHERE c.owner_id = ? AND c.deleted_at IS NULL
      ) WHERE balance > 0
      ''',
      [ownerId],
    );
    final today = AppDates.today(now);
    final collected = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount_centavos), 0) AS total FROM customer_payments
      WHERE owner_id = ? AND voided_at IS NULL AND paid_at >= ? AND paid_at < ?
      ''',
      [ownerId, DbValues.ms(today.start), DbValues.ms(today.end)],
    );
    return UtangSummary(
      totalCentavos: owing.first['total']! as int,
      customersOwing: owing.first['n']! as int,
      collectedTodayCentavos: collected.first['total']! as int,
    );
  }

  // ---- customers ----

  static String? _clean(String? s) {
    final c = s?.trim().replaceAll(RegExp(r'\s+'), ' ');
    return c == null || c.isEmpty ? null : c;
  }

  String? _check(String name, String? phone, String? note, int? limit) {
    if (name.isEmpty || name.length > 60) return CustomerRule.name;
    if (phone != null && phone.length > 20) return CustomerRule.phone;
    if (note != null && note.length > 120) return CustomerRule.note;
    if (limit != null &&
        (limit <= 0 || limit > AppConstants.maxAmountCentavos)) {
      return CustomerRule.limit;
    }
    return null;
  }

  Future<bool> _nameTaken(String name, {String? exceptId}) async {
    final rows = await database.db.rawQuery(
      '''
      SELECT 1 FROM customers WHERE owner_id = ? AND deleted_at IS NULL
        AND lower(name) = lower(?) AND id != ? LIMIT 1
      ''',
      [ownerId, name, exceptId ?? ''],
    );
    return rows.isNotEmpty;
  }

  Future<Result<Customer>> create({
    required String name,
    String? phone,
    String? note,
    int? creditLimitCentavos,
  }) => guardDb(() async {
    final n = cleanName(name), ph = _clean(phone), no = _clean(note);
    final problem = _check(n, ph, no, creditLimitCentavos);
    if (problem != null) return Err(AppFailure.invalidInput, problem);
    if (await _nameTaken(n)) return const Err(AppFailure.duplicateName);
    final now = _now();
    final c = Customer(
      id: _newId(),
      ownerId: ownerId,
      name: n,
      phone: ph,
      note: no,
      creditLimitCentavos: creditLimitCentavos,
      createdAt: now,
      updatedAt: now,
    );
    await database.db.insert('customers', c.toRow());
    changes.emit({AppTable.customers});
    return Ok(c);
  });

  Future<Result<Customer>> update(
    String id, {
    required String name,
    String? phone,
    String? note,
    int? creditLimitCentavos,
  }) => guardDb(() async {
    final current = (await find(id))?.customer;
    if (current == null || current.deletedAt != null) {
      return const Err(AppFailure.notFound);
    }
    final n = cleanName(name), ph = _clean(phone), no = _clean(note);
    final problem = _check(n, ph, no, creditLimitCentavos);
    if (problem != null) return Err(AppFailure.invalidInput, problem);
    if (await _nameTaken(n, exceptId: id)) {
      return const Err(AppFailure.duplicateName);
    }
    final updated = current.copyWith(
      name: n,
      phone: ph,
      clearPhone: ph == null,
      note: no,
      clearNote: no == null,
      creditLimitCentavos: creditLimitCentavos,
      clearLimit: creditLimitCentavos == null,
      updatedAt: _now(),
      sync: current.sync.edited(),
    );
    await database.db.update(
      'customers',
      updated.toRow(),
      where: 'id = ?',
      whereArgs: [id],
    );
    changes.emit({AppTable.customers});
    return Ok(updated);
  });

  /// Removes a customer who owes nothing. Their history stays.
  Future<Result<Customer>> remove(String id) => guardDb(() async {
    final found = await find(id);
    final current = found?.customer;
    if (current == null || current.deletedAt != null) {
      return const Err(AppFailure.notFound);
    }
    if (found!.balanceCentavos != 0) {
      return const Err(AppFailure.invalidInput, CustomerRule.stillOwes);
    }
    final now = _now();
    final updated = current.copyWith(
      deletedAt: now,
      updatedAt: now,
      sync: current.sync.edited(),
    );
    await database.db.update(
      'customers',
      updated.toRow(),
      where: 'id = ?',
      whereArgs: [id],
    );
    changes.emit({AppTable.customers});
    return Ok(updated);
  });

  // ---- payments ----

  /// Records money received. It may not be more than the balance.
  Future<Result<CustomerPayment>> recordPayment(
    String customerId,
    int amountCentavos, {
    String? note,
  }) => guardDb(() async {
    final no = _clean(note);
    if (no != null && no.length > 120) {
      return const Err(AppFailure.invalidInput, CustomerRule.note);
    }
    if (amountCentavos <= 0 ||
        amountCentavos > AppConstants.maxAmountCentavos) {
      return const Err(AppFailure.invalidInput, CustomerRule.amount);
    }
    final result = await database.transaction((txn) async {
      final rows = await txn.rawQuery(
        'SELECT c.*, ($_balance) AS balance FROM customers c WHERE c.id = ?',
        [customerId],
      );
      if (rows.isEmpty || rows.first['deleted_at'] != null) {
        return const Err<CustomerPayment>(AppFailure.notFound);
      }
      if (amountCentavos > (rows.first['balance']! as int)) {
        return const Err<CustomerPayment>(
          AppFailure.invalidInput,
          CustomerRule.moreThanBalance,
        );
      }
      final now = _now();
      final p = CustomerPayment(
        id: _newId(),
        ownerId: ownerId,
        customerId: customerId,
        amountCentavos: amountCentavos,
        note: no,
        paidAt: now,
        createdAt: now,
        updatedAt: now,
      );
      await txn.insert('customer_payments', p.toRow());
      return Ok(p);
    });
    if (result.isOk) changes.emit({AppTable.customerPayments});
    return result;
  });

  /// A payment typed by mistake. It stays in the history, crossed out.
  Future<Result<CustomerPayment>> voidPayment(String paymentId) =>
      guardDb(() async {
        final rows = await database.db.query(
          'customer_payments',
          where: 'id = ?',
          whereArgs: [paymentId],
        );
        if (rows.isEmpty) return const Err(AppFailure.notFound);
        final p = CustomerPayment.fromRow(rows.first);
        if (p.isVoided) return Ok(p);
        final voided = p.voided(_now());
        await database.db.update(
          'customer_payments',
          voided.toRow(),
          where: 'id = ?',
          whereArgs: [paymentId],
        );
        changes.emit({AppTable.customerPayments});
        return Ok(voided);
      });
}
