import '../core/database/app_database.dart';

/// One table that is backed up to Supabase.
class SyncTable {
  const SyncTable(
    this.name, {
    this.key = 'id',
    this.versioned = true,
    this.hasSyncStatus = true,
  });

  final String name;

  /// Primary key column (settings uses owner_id).
  final String key;

  /// Editable rows carry a version for the conflict rule.
  final bool versioned;

  /// sale_items have no sync columns: they go up with their sale.
  final bool hasSyncStatus;

  AppTable get appTable => AppTable.values.firstWhere((t) => t.sqlName == name);

  static const settings = SyncTable('settings', key: 'owner_id');
  static const categories = SyncTable('categories');
  static const products = SyncTable('products');
  static const sales = SyncTable('sales');
  static const saleItems = SyncTable(
    'sale_items',
    versioned: false,
    hasSyncStatus: false,
  );
  static const movements = SyncTable('stock_movements', versioned: false);
  static const notifications = SyncTable('notifications');
  static const customers = SyncTable('customers');
  static const customerPayments = SyncTable('customer_payments');
  static const staff = SyncTable('staff');

  /// Upload order follows foreign keys (docs section 10.3). Sales carry
  /// their items.
  static const pushOrder = [
    settings,
    categories,
    products,
    customers,
    staff,
    sales,
    movements,
    notifications,
    customerPayments,
  ];

  /// Download order, also by foreign keys.
  static const pullOrder = [
    settings,
    categories,
    products,
    customers,
    staff,
    sales,
    saleItems,
    movements,
    notifications,
    customerPayments,
  ];

  /// Tables whose rows wait for upload (have sync_status).
  static const withStatus = [
    settings,
    categories,
    products,
    customers,
    staff,
    sales,
    movements,
    notifications,
    customerPayments,
  ];

  static SyncTable byName(String name) =>
      pullOrder.firstWhere((t) => t.name == name);
}

/// Phone format <-> Supabase format.
///
/// The phone keeps times as UTC milliseconds and booleans as 0/1; the
/// server uses timestamptz and boolean. Columns ending in `_at` are times.
abstract final class SyncFormat {
  static const Set<String> _boolColumns = {
    'notify_low_stock',
    'notify_out_of_stock',
    'is_read',
  };

  /// Phone-only columns, never uploaded.
  static const Set<String> _localOnly = {'sync_status', 'sync_error'};

  static Map<String, Object?> toRemote(Map<String, Object?> row) => {
    for (final e in row.entries)
      if (!_localOnly.contains(e.key)) e.key: _outValue(e.key, e.value),
  };

  static Object? _outValue(String column, Object? value) {
    if (value == null) return null;
    if (column.endsWith('_at') && value is int) return isoFromMs(value);
    if (_boolColumns.contains(column) && value is int) return value == 1;
    return value;
  }

  /// A server row as a phone row, keeping only [columns] that exist on the
  /// phone. Marked synced, since it came from the cloud.
  static Map<String, Object?> fromRemote(
    Map<String, Object?> json,
    SyncTable table,
    Set<String> columns,
  ) {
    final row = <String, Object?>{};
    for (final e in json.entries) {
      if (!columns.contains(e.key) || _localOnly.contains(e.key)) continue;
      row[e.key] = _inValue(e.key, e.value);
    }
    if (table.hasSyncStatus) {
      row['sync_status'] = 'synced';
      row['sync_error'] = null;
    }
    return row;
  }

  static Object? _inValue(String column, Object? value) {
    if (value == null) return null;
    if (column.endsWith('_at') && value is String) return msFromIso(value);
    if (value is bool) return value ? 1 : 0;
    if (value is double && value == value.roundToDouble()) return value.toInt();
    return value;
  }

  static String isoFromMs(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

  static int msFromIso(String iso) =>
      DateTime.parse(iso).toUtc().millisecondsSinceEpoch;
}
