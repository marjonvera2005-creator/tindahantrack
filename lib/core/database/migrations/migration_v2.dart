/// Version 2 (barcode scanner): products get an optional barcode.
///
/// A barcode belongs to at most one product per owner (archived products
/// keep theirs; removed ones free it). Partial indexes need SQLite 3.8.0,
/// which Android 6 has.
const List<String> migrationV2 = [
  'ALTER TABLE products ADD COLUMN barcode TEXT '
      'CHECK (barcode IS NULL OR length(barcode) BETWEEN 1 AND 64)',
  'CREATE UNIQUE INDEX ux_products_barcode ON products(owner_id, barcode) '
      'WHERE barcode IS NOT NULL AND deleted_at IS NULL',
];
